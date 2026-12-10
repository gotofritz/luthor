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
    HStack(alignment: .top, spacing: 6) {
      Button {
        reopen()
      } label: {
        Image(systemName: "checkmark.circle.fill")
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
    .background(Color.secondary.opacity(0.12), in: .rect(cornerRadius: 5))
    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.3)))
    .contentShape(.rect)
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

/// The menu items that tick a block: Done for Now and Finished for a block of a task in steps mode, else Mark Block Done.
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
