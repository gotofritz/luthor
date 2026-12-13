import LuthorDomain

// The link between a block of the Hour grid and its entry in the Entries list: finishing the task, what an entry
// says of its block, and the highlight that shows which belongs to which. In its own file (SwiftLint file_length)
// rather than suppressed.
extension LibraryViewModel {
  /// Completes the whole task, whatever its mode: a series or a task in steps ends with Task finished, which
  /// the tick of a block never does. The steps not ticked are dropped.
  public func finishTask(_ taskID: TaskID) {
    let day = clock()
    pinPlace(of: taskID)
    perform { (log) throws(CommandError) in try commands.finish(taskID: taskID, today: day, log: log) }
  }

  /// Whether a task is finished by Task finished and not by a tick: a task in steps or a series, whose ticks are
  /// squares (one block, one step or occurrence). A standalone task has the round circle, which completes it.
  public func endsWithTaskFinished(_ taskID: TaskID) -> Bool {
    mode(of: taskID) != .standalone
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
