import LuthorDomain
import LuthorViewModels
import SwiftUI

/// A task that is done, or a block that is ticked, on the day grid where it stood: greyed and locked, so it cannot be
/// dragged and nothing can be dropped on it. The tick reopens the task, or unticks the block.
struct DoneBlockView: View {
  @Bindable var library: LibraryViewModel
  let task: TaskItem
  /// The ticked block of a task that is still open; `nil` for a task that is done.
  let blockID: BlockID?
  let start: Int
  let end: Int
  let hourHeight: CGFloat

  var body: some View {
    let height = blockHeight(minutes: end - start, hourHeight: hourHeight)
    let highlighted = blockID.map { library.isHighlighted(block: $0) } ?? false
    HStack(alignment: .top, spacing: 6) {
      Button {
        reopen()
      } label: {
        Image(
          systemName: blockID != nil && library.endsWithTaskFinished(task.id)
            ? "checkmark.square.fill" : "checkmark.circle.fill")
      }
      .buttonStyle(.plain)
      .help(blockID == nil ? "Done: click to reopen" : "Done: click to untick the block")
      Text("\(task.title)  \(EstimateScale.label(end - start))")
        .strikethrough()
        .lineLimit(1)
        .truncationMode(.tail)
      Spacer(minLength: 0)
    }
    .foregroundStyle(.secondary)
    .padding(.horizontal, 6)
    .compactBlock(height)
    .frame(height: height, alignment: .top)
    .background(Color.secondary.opacity(highlighted ? 0.25 : 0.12), in: .rect(cornerRadius: 5))
    .overlay(
      RoundedRectangle(cornerRadius: 5).stroke(
        Color.secondary.opacity(highlighted ? 0.7 : 0.3), lineWidth: highlighted ? 2.5 : 1)
    )
    .contentShape(.rect)
    .onHover { library.hover(block: $0 ? blockID : nil) }
    .help(blockTip(start: start, end: end, title: task.title))
    .contextMenu {
      Button(blockID == nil ? "Reopen" : "Mark Block Not Done") { reopen() }
    }
  }

  /// Reopens a done task, or unticks a block.
  private func reopen() {
    if let blockID {
      library.untickBlock(blockID)
    } else {
      library.reopen(task.id)
    }
  }
}

/// The menu items that tick a block: Done for Now and Finished for a block of a task in steps mode (Finished ticks it
/// and then finishes the task), else Mark Block Done.
struct TickBlockItems: View {
  let library: LibraryViewModel
  let taskID: TaskID
  let blockID: BlockID

  var body: some View {
    if library.mode(of: taskID) == .steps {
      Button("Done for Now") { library.tickBlock(blockID, as: .doneForNow) }
      Button("Finished") { library.tickBlock(blockID, as: .finished) }
    } else {
      Button("Mark Block Done") { library.tickBlock(blockID) }
    }
  }
}

/// The tick of a planned task. A block of a task in steps or of a series has a square one, which ticks and unticks the
/// block and its entry like a checkbox; the round one of a standalone task completes it.
struct BlockTickButton: View {
  let library: LibraryViewModel
  let taskID: TaskID
  let blockID: BlockID?

  var body: some View {
    if let blockID, library.endsWithTaskFinished(taskID) {
      Button {
        library.toggleBlock(blockID)
      } label: {
        Image(systemName: "square")
      }
      .buttonStyle(.plain)
      .help("Tick this block")
    } else {
      Button {
        library.complete(taskID)
      } label: {
        Image(systemName: "circle")
      }
      .buttonStyle(.plain)
      .help("Complete")
    }
  }
}
