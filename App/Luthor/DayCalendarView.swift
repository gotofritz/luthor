import Foundation
import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The day shown as a day in a calendar: its zoom buttons and
/// the planned tasks on an hour grid, each as tall as its estimate. A task stands at the time it was given (drag
/// a candidate onto the grid, drag a block to another time, or Set Times…); the others follow one another
/// from the day start, or from now on today. Drag a block onto the candidates to take it off the plan.
struct DayCalendarColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var zoom = DayZoom()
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
          addingBlock = true
        } label: {
          Image(systemName: "calendar.badge.plus")
        }
        .help("Add a block of untracked time, such as lunch")
        Button {
          zoom.zoomOut()
        } label: {
          Image(systemName: "minus.magnifyingglass")
        }
        .disabled(!zoom.canZoomOut)
        .help("Zoom out")
        Button {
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
      Divider()
      DayGrid(library: library, hourHeight: zoom.hourHeight)
    }
    .sheet(isPresented: $addingBlock) {
      DayBlockSheet(library: library, block: nil, suggestedStart: library.plan.dayStart) { addingBlock = false }
    }
    .frame(width: 420)
  }
}

/// How tall an hour of the grid is: a few steps to zoom between.
private struct DayZoom {
  private static let heights: [CGFloat] = [24, 36, 56, 84, 120]
  private var step = 3

  var hourHeight: CGFloat { Self.heights[step] }
  var canZoomIn: Bool { step < Self.heights.count - 1 }
  var canZoomOut: Bool { step > 0 }

  mutating func zoomIn() {
    if canZoomIn { step += 1 }
  }

  mutating func zoomOut() {
    if canZoomOut { step -= 1 }
  }
}

/// What the times sheet is for: the times of a planned task, or splitting it in two steps.
private enum Timing: Identifiable {
  case times(TaskID)
  case split(TaskID)

  var id: String {
    switch self {
    case .times(let id): "times:\(id.rawValue)"
    case .split(let id): "split:\(id.rawValue)"
    }
  }
}

/// The hour grid, scrolled to the start of the day.
/// The hour at the top of the grid, a box so that the grid can note it as it is drawn.
private final class GridOrigin {
  var hour = 0
}

private struct DayGrid: View {
  @Environment(\.theme) private var theme
  @Bindable var library: LibraryViewModel
  let hourHeight: CGFloat
  @State private var timing: Timing?
  @State private var editingBlock: DayBlock?
  /// The first hour of the grid before a drag began, kept while it lasts.
  @State private var origin = GridOrigin()

  private static let labelWidth: CGFloat = 48
  /// How long the grid shows from the day start, when the day holds nothing later: eight hours.
  private static let shownMinutes = 8 * 60

  var body: some View {
    let plan = library.plan
    let slots = library.planSlots
    let done = library.planDone
    let firstStart = min(slots.first?.start ?? plan.dayStart, done.first?.start ?? plan.dayStart)
    // The first hour shown follows the earliest task, but not while a drag is over the day: the dragged block is
    // the earliest one as it passes, and a grid that re-starts under the pointer makes the block jump by an hour.
    let firstHour = gridFirstHour(resting: max(0, min(plan.dayStart, firstStart) / 60 - 1))
    let lastEnd = max(slots.map(\.end).max() ?? 0, done.map(\.end).max() ?? 0)
    let lastHour = min((library.dayLimit + 59) / 60, (max(plan.dayStart + Self.shownMinutes, lastEnd) + 59) / 60 + 1)
    ScrollViewReader { proxy in
      ScrollView {
        ZStack(alignment: .topLeading) {
          grid(firstHour: firstHour, lastHour: lastHour)
          ForEach(library.planBlocks, id: \.id) { dayBlock in
            untracked(dayBlock, firstHour: firstHour)
          }
          taskLayers(slots, firstHour: firstHour)
          if library.planDate == library.today {
            nowLine(firstHour: firstHour)
          }
        }
        .frame(height: CGFloat(lastHour - firstHour) * hourHeight)
        .padding(.trailing, 12)
        .padding(.bottom, 24)
        .onDrop(
          of: [.text],
          delegate: DayDropDelegate(library: library, firstHour: firstHour, hourHeight: hourHeight))
      }
      .onAppear { proxy.scrollTo(plan.dayStart / 60, anchor: .top) }
    }
    .sheet(item: $editingBlock) { editing in
      DayBlockSheet(library: library, block: editing, suggestedStart: editing.start) { editingBlock = nil }
    }
    .sheet(item: $timing) { target in
      switch target {
      case .times(let taskID):
        let slot = library.planSlots.first { $0.entry.task.id == taskID }
        let start = slot?.start ?? plan.dayStart
        TimesSheet(
          library: library, heading: "Set Times", slot: (start, slot?.end ?? start + 30), offersEstimate: true,
          apply: { start, end in library.setTimes(taskID, start: start, end: end) },
          close: { timing = nil })
      case .split(let taskID):
        if let editor = library.splitEditor(of: taskID) {
          SplitSheet(
            library: library, editor: editor,
            apply: { times, deferred in library.splitTask(taskID, times: times, deferring: deferred) },
            close: { timing = nil })
        }
      }
    }
  }

  /// The done tasks, locked in their places, then the planned ones.
  @ViewBuilder
  private func taskLayers(_ slots: [PlanSlot], firstHour: Int) -> some View {
    ForEach(library.planDone, id: \.entry.task.id) { slot in
      DoneBlockView(library: library, task: slot.entry.task, start: slot.start, end: slot.end, hourHeight: hourHeight)
        .padding(.leading, Self.labelWidth + 8)
        .padding(.top, offset(slot.start, firstHour: firstHour))
    }
    ForEach(slots, id: \.entry.task.id) { slot in
      block(slot, firstHour: firstHour)
    }
  }

  private func untracked(_ dayBlock: DayBlock, firstHour: Int) -> some View {
    DayBlockView(
      block: dayBlock, hourHeight: hourHeight, dragTip: library.dragTip(ofBlock: dayBlock.id),
      edit: { editingBlock = dayBlock },
      delete: { library.removeBlock(dayBlock.id) },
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
    let height = blockHeight(minutes: entry.minutes, hourHeight: hourHeight)
    return HStack(alignment: .top, spacing: 6) {
      Button {
        library.complete(entry.task.id)
      } label: {
        Image(systemName: "circle")
      }
      .buttonStyle(.plain)
      .help("Complete")
      blockLabel(slot, height: height)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 6)
    .compactBlock(height)
    .frame(height: height, alignment: .top)
    .background(theme.block.opacity(isSelected ? 0.6 : 0.4), in: .rect(cornerRadius: 5))
    .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.block.opacity(0.8)))
    .contentShape(.rect)
    .help(blockTip(start: slot.start, end: slot.end, title: entry.task.title))
    .dragTipLabel(library.dragTip(ofTask: entry.task.id))
    .onTapGesture(count: 2) { timing = .times(entry.task.id) }
    .onTapGesture { library.selection = entry.task.id }
    .onDrag {
      library.beginDrag(task: entry.task.id)
      return NSItemProvider(object: entry.task.id.rawValue as NSString)
    } preview: {
      // The block itself moves to where it would land; the picture under the pointer is only a small label, so the
      // task is not seen twice.
      Text(entry.task.title)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(theme.block.opacity(0.8), in: .capsule)
    }
    .contextMenu { blockMenu(entry) }
    .padding(.leading, Self.labelWidth + 8)
    .padding(.top, offset(slot.start, firstHour: firstHour))
  }

  /// The title and times of a planned task: one line, cut off with an ellipsis, in a short block; two in a tall one.
  @ViewBuilder
  private func blockLabel(_ slot: PlanSlot, height: CGFloat) -> some View {
    let entry = slot.entry
    let times = EstimateScale.label(slot.end - slot.start)
    let range = "\(clockText(slot.start)) - \(clockText(slot.end))"
    if height < 44 {
      Text("\(entry.task.title)  \(times)")
        .lineLimit(1)
        .truncationMode(.tail)
    } else {
      VStack(alignment: .leading, spacing: 0) {
        Text(entry.task.title)
          .lineLimit(1)
        Text("\(range) · \(times)")
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
  }

  @ViewBuilder
  private func blockMenu(_ entry: PlanEntry) -> some View {
    if library.planDate == library.today {
      if library.isRunning(entry.task.id) {
        Button("Stop Now") { library.stopNow(entry.task.id) }
      } else {
        Button("Start Now") { library.startNow(entry.task.id) }
      }
    }
    Button("Set Times…") { timing = .times(entry.task.id) }
    Button("Split…") { timing = .split(entry.task.id) }
    Button("Back to Candidates") { library.removeFromPlan(entry.task.id) }
    Divider()
    Button("Move Earlier") { library.moveInDay(entry.task.id, by: -1) }
    Button("Move Later") { library.moveInDay(entry.task.id, by: 1) }
    Divider()
    DecisionMenuItems(library: library, taskID: entry.task.id)
  }
}
