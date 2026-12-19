import LuthorDomain
import LuthorViewModels
import SwiftUI

/// A task that is done, or a block that is ticked, on the day grid where it stood: greyed, with its card a click away.
/// It is dragged and timed like a planned block, and nothing dropped on it stays there. The tick reopens the task, or
/// unticks the block.
struct DoneBlockView: View {
  @Bindable var library: LibraryViewModel
  let task: TaskItem
  /// The block it stands for; `nil` for a done task that was only given a start, which has no block to drag or time.
  let blockID: BlockID?
  let start: Int
  let end: Int
  let hourHeight: CGFloat
  /// Opens the times sheet of a block.
  let edit: (BlockID) -> Void

  var body: some View {
    let height = blockHeight(minutes: end - start, hourHeight: hourHeight)
    let highlighted = blockID.map { library.isHighlighted(block: $0) } ?? false
    let isSelected = library.selection == task.id
    let completed = library.isCompleted(task.id)
    HStack(alignment: .top, spacing: 6) {
      Button {
        undo()
      } label: {
        Image(
          systemName: !completed && library.endsWithTaskFinished(task.id)
            ? "checkmark.square.fill" : "checkmark.circle.fill")
      }
      .buttonStyle(.plain)
      .help(completed ? "Done: click to reopen" : "Done: click to untick the block")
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
    .background(
      Color.secondary.opacity(isSelected || highlighted ? 0.25 : 0.12), in: .rect(cornerRadius: 5)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 5).stroke(
        Color.secondary.opacity(highlighted ? 0.7 : 0.3), lineWidth: highlighted ? 2.5 : 1)
    )
    .contentShape(.rect)
    .onHover { library.hover(block: $0 ? blockID : nil) }
    .help(blockTip(start: start, end: end, title: task.title))
    .dragTipLabel(blockID.flatMap { library.dragTip(ofBlock: $0) })
    .onTapGesture(count: 2) { if let blockID { edit(blockID) } }
    .onTapGesture { library.selection = task.id }
    .onDrag {
      // Only a block can be dragged: a done task that has none stays where it is.
      guard let blockID else { return NSItemProvider() }
      library.beginDrag(block: blockID)
      return NSItemProvider(object: DayBlockView.payload(blockID) as NSString)
    } preview: {
      Text(task.title)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.secondary.opacity(0.4), in: .capsule)
    }
    .contextMenu {
      Button(completed ? "Reopen" : "Mark Block Not Done") { undo() }
      if let blockID {
        Button("Edit Times…") { edit(blockID) }
      }
      if library.canAddAnotherBlock(of: task.id) {
        Button("Add Another Block") { library.addAnotherBlock(of: task.id) }
      }
    }
  }

  /// Takes the finished block back: reopens a done task, or unticks the block of one that is still open.
  private func undo() {
    library.undoFinished(task.id, block: blockID)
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
