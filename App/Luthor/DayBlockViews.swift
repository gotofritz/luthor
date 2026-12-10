import LuthorDomain
import LuthorViewModels
import SwiftUI

/// A block of untracked time on the day grid, such as lunch: grey rather than the accent, so it reads as time
/// the plan keeps clear. Drag it to another time; double-click or Edit Times… changes it, Delete takes it off.
struct DayBlockView: View {
  let block: DayBlock
  let hourHeight: CGFloat
  /// While the block is dragged, what it says at the place it would land.
  let dragTip: String?
  let edit: () -> Void
  let delete: () -> Void
  let toggleDone: () -> Void
  let move: (Int) -> Void
  let dragStarted: () -> Void

  var body: some View {
    let height = blockHeight(minutes: block.end - block.start, hourHeight: hourHeight)
    let times = EstimateScale.label(block.end - block.start)
    Group {
      if height < 44 {
        Text("\(block.isDone ? "✓ " : "")\(block.title)  \(times)")
          .lineLimit(1)
          .truncationMode(.tail)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Text(block.title)
            .lineLimit(1)
          Text("\(clockText(block.start)) - \(clockText(block.end)) · \(times)")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    }
    .padding(.horizontal, 6)
    .compactBlock(height)
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: height, alignment: .top)
    .opacity(block.isDone ? 0.6 : 1)
    .background(Color.gray.opacity(block.isDone ? 0.15 : 0.28), in: .rect(cornerRadius: 5))
    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.gray.opacity(0.6), style: StrokeStyle(dash: [4, 3])))
    .contentShape(.rect)
    .help(blockTip(start: block.start, end: block.end, title: block.title))
    .dragTipLabel(dragTip)
    .onTapGesture(count: 2, perform: edit)
    .onDrag {
      dragStarted()
      return NSItemProvider(object: DayBlockView.payload(block.id) as NSString)
    } preview: {
      // Only a small label follows the pointer; the block itself shows where it would land.
      Text(block.title)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.gray.opacity(0.5), in: .capsule)
    }
    .contextMenu {
      Button("Edit Times…", action: edit)
      Button(block.isDone ? "Mark Not Done" : "Mark Done", action: toggleDone)
      Divider()
      Button("Move Earlier") { move(-1) }
      Button("Move Later") { move(1) }
      Divider()
      Button("Delete", role: .destructive, action: delete)
    }
  }

  /// What a dragged block carries, so a drop on the grid can tell it from a task.
  static func payload(_ id: BlockID) -> String { "block:\(id.rawValue)" }

  /// The block a dropped payload names, if it is one.
  static func blockID(in payload: String) -> BlockID? {
    payload.hasPrefix("block:") ? BlockID(String(payload.dropFirst("block:".count))) : nil
  }
}

/// Asks for the title and times of a new block, or changes the one given.
struct DayBlockSheet: View {
  @Bindable var library: LibraryViewModel
  let block: DayBlock?
  /// What sits next to the block on the calendar; `nil` for a block still to be added, which has no place yet.
  let neighbours: DayNeighbours?
  @State private var title: String
  @State private var start: Date
  @State private var end: Date
  let close: () -> Void

  init(library: LibraryViewModel, block: DayBlock?, suggestedStart: Int, close: @escaping () -> Void) {
    self.library = library
    self.block = block
    self.neighbours = block.map { library.neighbours(ofBlock: $0.id) }
    self.close = close
    _title = State(initialValue: block?.title ?? "")
    _start = State(initialValue: clockDate(minutes: block?.start ?? suggestedStart))
    _end = State(initialValue: clockDate(minutes: block?.end ?? min(suggestedStart + 60, 24 * 60 - 1)))
  }

  private var endMinute: Int { endMinutes(end, after: minutesOfDay(start)) }

  private var isValid: Bool { endMinute > minutesOfDay(start) && endMinute <= library.dayLimit }

  var body: some View {
    Form {
      TextField("What", text: $title, prompt: Text("Lunch"))
      TimeRow(
        library: library, title: "Starts at", time: $start, neighbourTitle: neighbours.map { _ in "Previous Task" },
        neighbour: neighbours?.previousEnd)
      TimeRow(
        library: library, title: "Ends at", time: $end, neighbourTitle: neighbours.map { _ in "Next Task" },
        neighbour: neighbours?.nextStart)
      HStack {
        if let block {
          Button("Delete", role: .destructive) {
            library.removeBlock(block.id)
            close()
          }
        }
        Spacer()
        Button("Cancel", role: .cancel, action: close)
        Button(block == nil ? "Add" : "OK") {
          if let block {
            library.updateBlock(block.id, title: title, start: minutesOfDay(start), end: endMinute)
          } else {
            library.addBlock(title: title, start: minutesOfDay(start), end: endMinute)
          }
          close()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!isValid)
      }
    }
    .padding()
    .frame(width: neighbours == nil ? 320 : 440)
  }
}
