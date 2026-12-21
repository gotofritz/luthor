import LuthorDomain

// The link between a block of the Hour grid and its entry in the Entries list: finishing the task, what an entry
// says of its block, and the highlight that shows which belongs to which. In its own file (SwiftLint file_length)
// rather than suppressed.
extension LibraryViewModel {
  /// Completes the whole task, a repeating one too, which the tick of a block never does. The entries not ticked
  /// are dropped.
  public func finishTask(_ taskID: TaskID) {
    let day = clock()
    pinPlace(of: taskID)
    perform { (log) throws(CommandError) in try commands.finish(taskID: taskID, today: day, log: log) }
  }

  /// Whether the task has a repeat rule: its tick finishes an occurrence, and only Task finished completes it.
  public func isRepeating(_ taskID: TaskID) -> Bool {
    observing { $0.isRepeatingTask(taskID) }
  }

  /// What an entry says before its text: the day, start and length of its block if it has one, even while it is not
  /// ticked, else what the entry has itself (see `entryDetail`); `nil` when it has none of them.
  public func detail(of entry: TaskEntry, in taskID: TaskID) -> String? {
    observing { state in
      guard let linked = state.blocks(of: taskID).first(where: { $0.block.entryID == entry.id }) else {
        return entryDetail(entry)
      }
      return [
        linked.date.isoString, clockText(linked.block.start),
        EstimateScale.label(linked.block.end - linked.block.start),
      ].joined(separator: " ")
    }
  }

  /// Notes that the pointer is over a block, or with `nil` off it: its entry shows highlighted.
  public func hover(block blockID: BlockID?) {
    guard hoveredBlockID != blockID else { return }
    hoveredBlockID = blockID
  }

  /// Notes that the pointer is over an entry, or with `nil` off it: its block shows highlighted.
  public func hover(entry entryID: EntryID?) {
    guard hoveredEntryID != entryID else { return }
    hoveredEntryID = entryID
  }

  /// Whether the entry is the one of the block the pointer is over, or is the one it is over itself.
  public func isHighlighted(entry entryID: EntryID) -> Bool {
    if hoveredEntryID == entryID { return true }
    guard let hovered = hoveredBlockID else { return false }
    return observing { $0.block(hovered)?.block.entryID == entryID }
  }

  /// Whether the block is the one of the entry the pointer is over, or is the one it is over itself.
  public func isHighlighted(block blockID: BlockID) -> Bool {
    if hoveredBlockID == blockID { return true }
    guard let hovered = hoveredEntryID else { return false }
    return observing { $0.block(blockID)?.block.entryID == hovered }
  }
}
