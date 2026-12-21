import Foundation
import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The day shown as a day in a calendar: its zoom buttons and
/// the planned tasks on an hour grid, each as tall as its estimate. A task stands at the time it was given (drag
/// a candidate onto the grid, drag a block to another time, or Edit Times…); the others follow one another
/// from the day start, or from now on today. Drag a block onto the candidates to take it off the plan.
struct DayCalendarColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var zoom = DayZoom()
  @State private var keeper = GridScrollKeeper()
  @State private var addingBlock = false

  var body: some View {
    VStack(spacing: 0) {
      PlanReviewToggle(library: library)
        .padding([.horizontal, .top], 12)
        .frame(maxWidth: .infinity, alignment: .leading)
      DayHeader(library: library)
      HStack {
        Spacer()
        Button {
          library.addTaskOnShownDay()
        } label: {
          Image(systemName: "plus")
        }
        .help("Add a task planned for this day")
        .accessibilityLabel("Add a task")
        Button {
          addingBlock = true
        } label: {
          Image(systemName: "calendar.badge.plus")
        }
        .help("Add a block of untracked time, such as lunch")
        Button {
          keeper.noteCentre(hourHeight: zoom.hourHeight)
          zoom.zoomOut()
        } label: {
          Image(systemName: "minus.magnifyingglass")
        }
        .disabled(!zoom.canZoomOut)
        .help("Zoom out")
        Button {
          keeper.noteCentre(hourHeight: zoom.hourHeight)
          zoom.zoomIn()
        } label: {
          Image(systemName: "plus.magnifyingglass")
        }
        .disabled(!zoom.canZoomIn)
        .help("Zoom in")
      }
      .buttonStyle(.borderless)
      .padding(.horizontal, 12)
      .padding(.bottom, 8)
      AllDayEventsStrip(library: library, events: library.planAllDayEvents)
      Divider()
      DayGrid(library: library, hourHeight: CGFloat(zoom.hourHeight), keeper: keeper)
    }
    .sheet(isPresented: $addingBlock) {
      DayBlockSheet(library: library, block: nil, suggestedStart: library.plan.dayStart) { addingBlock = false }
    }
    .frame(width: 420)
  }
}

/// What the times sheet is open on: a block of the day, or a task that follows the plan (which has no block yet).
private struct Timing: Identifiable {
  let taskID: TaskID?
  let blockID: BlockID?
  var id: String { blockID?.rawValue ?? taskID?.rawValue ?? "" }

  init(_ slot: PlanSlot) {
    taskID = slot.entry.task.id
    blockID = slot.blockID
  }

  init(block: BlockID) {
    taskID = nil
    blockID = block
  }
}

/// The hour at the top of the grid, a box so that the grid can note it as it is drawn.
private final class GridOrigin {
  var hour = 0
}

/// The two ends of a span being drawn on the grid, as minutes after midnight.
private struct DrawnStroke {
  let anchor: Int
  let pointer: Int
}

/// The hour grid, scrolled to the time now on today, else to the start of the day.
private struct DayGrid: View {
  @Environment(\.theme) private var theme
  @Bindable var library: LibraryViewModel
  let hourHeight: CGFloat
  let keeper: GridScrollKeeper
  @State private var timing: Timing?
  @State private var editingBlock: DayBlock?
  /// The first hour of the grid before a drag began, kept while it lasts.
  @State private var origin = GridOrigin()
  /// The span being drawn on an empty part of the grid, as the minutes under the pointer at both ends.
  @State private var drawing: DrawnStroke?

  private static let labelWidth: CGFloat = 48
  private static let verticalPadding = CGFloat(DayGridLayout.verticalPadding)
  private static let nowAnchorID = "now"

  var body: some View {
    let plan = library.plan
    let slots = library.planSlots
    let done = library.planDone
    let events = library.planEvents
    let firstStart = min(
      slots.first?.start ?? plan.dayStart, done.first?.start ?? plan.dayStart, events.first?.start ?? plan.dayStart)
    // The first hour shown follows the earliest task, but not while a drag is over the day: the dragged block is
    // the earliest one as it passes, and a grid that re-starts under the pointer makes the block jump by an hour.
    let firstHour = gridFirstHour(resting: max(0, min(plan.dayStart, firstStart) / 60 - 1))
    let lastHour = DayGridLayout.lastHour(dayLimit: library.dayLimit)
    let gridHeight = CGFloat(lastHour - firstHour) * hourHeight + 2 * Self.verticalPadding
    ScrollViewReader { proxy in
      ScrollView {
        ZStack(alignment: .topLeading) {
          grid(firstHour: firstHour, lastHour: lastHour)
            .contentShape(.rect)
            .gesture(drawGesture(firstHour: firstHour))
          if let drawing, let span = library.drawnSpan(between: drawing.anchor, and: drawing.pointer) {
            drawnBand(span, firstHour: firstHour)
          }
          ForEach(library.planEvents) { event in
            DayEventView(library: library, event: event, hourHeight: hourHeight)
              .padding(.leading, Self.labelWidth + 8)
              .padding(.top, offset(event.start, firstHour: firstHour))
          }
          ForEach(library.planBlocks, id: \.id) { dayBlock in
            untracked(dayBlock, firstHour: firstHour)
          }
          taskLayers(slots, firstHour: firstHour)
          if library.planDate == library.today {
            nowLine(firstHour: firstHour)
            nowAnchor(firstHour: firstHour)
          }
        }
        .frame(height: gridHeight - 2 * Self.verticalPadding)
        .keepingCentre(keeper, hourHeight: hourHeight)
        .padding(.trailing, 12)
        .padding(.vertical, Self.verticalPadding)
        .onDrop(
          of: [.text],
          delegate: DayDropDelegate(
            library: library, firstHour: firstHour, hourHeight: hourHeight, topInset: Self.verticalPadding))
      }
      .onAppear { focus(proxy) }
      .onChange(of: library.planDate) { focus(proxy) }
    }
    .sheet(item: $editingBlock) { editing in
      DayBlockSheet(library: library, block: editing, suggestedStart: editing.start) { editingBlock = nil }
    }
    .sheet(item: $timing) { target in
      if let blockID = target.blockID, let form = library.timesForm(ofBlock: blockID) {
        TimesSheet(
          library: library, form: form, neighbours: library.neighbours(ofBlock: blockID),
          apply: { library.applyTimes($0, toBlock: blockID) }, close: { timing = nil })
      } else if let taskID = target.taskID, let form = library.timesForm(ofTask: taskID) {
        TimesSheet(
          library: library, form: form, neighbours: library.neighbours(ofTask: taskID),
          apply: { library.applyTimes($0, toTask: taskID) }, close: { timing = nil })
      }
    }
  }

  /// Drawing on the grid where nothing stands: press, drag and release makes a task of that span. The tasks and
  /// blocks above the grid take the press themselves, so a drawing always starts on an empty place.
  private func drawGesture(firstHour: Int) -> some Gesture {
    func minute(_ top: CGFloat) -> Int {
      gridMinute(fromTop: Double(top), firstHour: firstHour, hourHeight: Double(hourHeight))
    }
    return DragGesture(minimumDistance: 4)
      .onChanged { drawing = DrawnStroke(anchor: minute($0.startLocation.y), pointer: minute($0.location.y)) }
      .onEnded {
        drawing = nil
        library.addTaskDrawn(between: minute($0.startLocation.y), and: minute($0.location.y))
      }
  }

  /// The span being drawn: tinted like a planned task, red where it would run into something.
  private func drawnBand(_ span: DrawnSpan, firstHour: Int) -> some View {
    let tint = span.isFree ? theme.block : Color.red
    return RoundedRectangle(cornerRadius: 5)
      .fill(tint.opacity(0.3))
      .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(tint.opacity(0.8), style: StrokeStyle(dash: [4, 3])))
      .overlay(alignment: .topLeading) {
        Text("\(clockText(span.start)) - \(clockText(span.end))")
          .font(.caption)
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
      }
      .frame(height: CGFloat(span.end - span.start) * hourHeight / 60)
      .padding(.leading, Self.labelWidth + 8)
      .padding(.top, offset(span.start, firstHour: firstHour))
      .allowsHitTesting(false)
  }

  /// The done tasks, locked in their places, then the planned ones.
  @ViewBuilder
  private func taskLayers(_ slots: [PlanSlot], firstHour: Int) -> some View {
    ForEach(library.planDone, id: \.id) { slot in
      DoneBlockView(
        library: library, task: slot.entry.task, blockID: slot.blockID, start: slot.start, end: slot.end,
        hourHeight: hourHeight, edit: { timing = Timing(block: $0) }
      )
      .padding(.leading, Self.labelWidth + 8)
      .padding(.top, offset(slot.start, firstHour: firstHour))
    }
    ForEach(slots, id: \.id) { slot in
      block(slot, firstHour: firstHour)
    }
  }

  private func untracked(_ dayBlock: DayBlock, firstHour: Int) -> some View {
    DayBlockView(
      block: dayBlock, hourHeight: hourHeight, dragTip: library.dragTip(ofBlock: dayBlock.id),
      edit: { editingBlock = dayBlock },
      delete: { library.removeBlock(dayBlock.id) },
      toggleDone: { dayBlock.isDone ? library.untickBlock(dayBlock.id) : library.tickBlock(dayBlock.id) },
      move: { library.moveBlockInDay(dayBlock.id, by: $0) },
      dragStarted: {
        library.beginDrag(block: dayBlock.id)
      }
    )
    .padding(.leading, Self.labelWidth + 8)
    .padding(.top, offset(dayBlock.start, firstHour: firstHour))
  }

  private func offset(_ minute: Int, firstHour: Int) -> CGFloat {
    CGFloat(minute - firstHour * 60) * hourHeight / 60
  }

  /// The first hour shown follows the earliest task, but not while a drag is over the day: the dragged block is
  /// the earliest one as it passes, and a grid that re-starts under the pointer makes the block jump by an hour.
  private func gridFirstHour(resting: Int) -> Int {
    guard library.dragPreview != nil || library.blockPreview != nil else {
      origin.hour = resting
      return resting
    }
    return origin.hour
  }

  /// A row for each hour, with its label.
  private func grid(firstHour: Int, lastHour: Int) -> some View {
    ZStack(alignment: .topLeading) {
      VStack(spacing: 0) {
        ForEach(firstHour..<lastHour, id: \.self) { hour in
          HStack(alignment: .top, spacing: 6) {
            Text(clockText(hour * 60))
              .font(.caption)
              .foregroundStyle(.secondary)
              .frame(width: Self.labelWidth, alignment: .trailing)
            VStack(spacing: 0) {
              Divider()
              Spacer()
            }
          }
          .frame(height: hourHeight)
          .id(hour)
        }
      }
    }
  }

  /// A red line at the time now, on today. It looks at the clock again every half minute.
  private func nowLine(firstHour: Int) -> some View {
    TimelineView(.periodic(from: .now, by: 30)) { _ in
      Rectangle()
        .fill(Color.red)
        .frame(height: 1)
        .padding(.leading, Self.labelWidth + 6)
        .padding(.top, max(0, offset(library.minuteOfDay, firstHour: firstHour)))
        .allowsHitTesting(false)
    }
  }

  private func block(_ slot: PlanSlot, firstHour: Int) -> some View {
    let entry = slot.entry
    let isSelected = library.selection == entry.task.id
    let height = blockHeight(minutes: slot.end - slot.start, hourHeight: hourHeight)
    let highlighted = slot.blockID.map { library.isHighlighted(block: $0) } ?? false
    return HStack(alignment: .top, spacing: 6) {
      BlockTickButton(library: library, taskID: entry.task.id, blockID: slot.blockID)
      blockLabel(slot, height: height)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 6)
    .compactBlock(height)
    .frame(height: height, alignment: .top)
    .background(theme.block.opacity(isSelected || highlighted ? 0.6 : 0.4), in: .rect(cornerRadius: 5))
    .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.block.opacity(0.8), lineWidth: highlighted ? 2.5 : 1))
    .contentShape(.rect)
    .onHover { library.hover(block: $0 ? slot.blockID : nil) }
    .help(blockTip(start: slot.start, end: slot.end, title: library.blockLabel(of: entry.task, block: slot.blockID)))
    .dragTipLabel(slot.blockID.flatMap { library.dragTip(ofBlock: $0) } ?? library.dragTip(ofTask: entry.task.id))
    .onTapGesture(count: 2) { timing = Timing(slot) }
    .onTapGesture { library.selection = entry.task.id }
    .onDrag {
      // A block of the task is dragged as a block; a task that follows the plan, as the task.
      if let blockID = slot.blockID {
        library.beginDrag(block: blockID)
        return NSItemProvider(object: DayBlockView.payload(blockID) as NSString)
      }
      library.beginDrag(task: entry.task.id)
      return NSItemProvider(object: entry.task.id.rawValue as NSString)
    } preview: {
      // The block itself moves to where it would land; the picture under the pointer is only a small label, so the
      // task is not seen twice.
      Text(library.blockLabel(of: entry.task, block: slot.blockID))
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(theme.block.opacity(0.8), in: .capsule)
    }
    .contextMenu { blockMenu(slot) }
    .padding(.leading, Self.labelWidth + 8)
    .padding(.top, offset(slot.start, firstHour: firstHour))
  }

  /// The title and times of a planned task: one line, cut off with an ellipsis, in a short block; two in a tall one.
  @ViewBuilder
  private func blockLabel(_ slot: PlanSlot, height: CGFloat) -> some View {
    let entry = slot.entry
    let name = library.blockLabel(of: entry.task, block: slot.blockID)
    let times = EstimateScale.label(slot.end - slot.start)
    let range = "\(clockText(slot.start)) - \(clockText(slot.end))"
    if height < 44 {
      Text("\(name)  \(times)")
        .lineLimit(1)
        .truncationMode(.tail)
    } else {
      VStack(alignment: .leading, spacing: 0) {
        Text(name)
          .lineLimit(1)
        Text("\(range) · \(times)")
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
  }

  @ViewBuilder
  private func blockMenu(_ slot: PlanSlot) -> some View {
    let entry = slot.entry
    if library.planDate == library.today {
      if library.isRunning(entry.task.id) {
        Button("Stop Now") { library.stopNow(entry.task.id) }
      } else {
        Button("Start Now") { library.startNow(entry.task.id) }
      }
    }
    Button("Edit Times…") { timing = Timing(slot) }
    if library.canAddAnotherBlock(of: entry.task.id) {
      Button("Add Another Block") { library.addAnotherBlock(of: entry.task.id) }
    }
    if let blockID = slot.blockID {
      TickBlockItems(library: library, taskID: entry.task.id, blockID: blockID)
      Button("Remove This Block", role: .destructive) { library.removeBlock(blockID) }
    }
    Button("Back to Candidates") { library.removeFromPlan(entry.task.id) }
    Divider()
    Button("Move Earlier") { library.moveInDay(slot, by: -1) }
    Button("Move Later") { library.moveInDay(slot, by: 1) }
    Divider()
    DecisionMenuItems(library: library, taskID: entry.task.id)
  }
}

extension DayGrid {
  /// Scrolls the grid to what matters: on today the time now, a little above the middle (the golden ratio of the
  /// height); on another day the day start, at the top.
  private func focus(_ proxy: ScrollViewProxy) {
    guard !keeper.isZooming else { return }
    if library.planDate == library.today {
      proxy.scrollTo(Self.nowAnchorID, anchor: UnitPoint(x: 0, y: DayGridLayout.nowAnchor))
    } else {
      proxy.scrollTo(library.plan.dayStart / 60, anchor: .top)
    }
  }

  /// A point, with no look, at the time now: what the scroll view brings to the golden ratio of its height.
  private func nowAnchor(firstHour: Int) -> some View {
    VStack(spacing: 0) {
      Spacer().frame(height: max(0, offset(library.minuteOfDay, firstHour: firstHour)))
      Color.clear.frame(width: 1, height: 1).id(Self.nowAnchorID)
    }
    .allowsHitTesting(false)
  }
}
