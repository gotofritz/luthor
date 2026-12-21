/// What ticking a block of a task does to the task.
public enum StepOutcome: Equatable, Sendable {
  /// The sitting is logged and the task stays open.
  case doneForNow
  /// The sitting is logged and the task is completed, which drops the entries not ticked.
  case finished
}

// Ticking a block: the entry it is for is ticked with the block's times, and the task either stays open or is
// finished. In its own file (SwiftLint file_length) rather than suppressed.
extension Commands {
  /// Ticks the block `blockID` of an open task and logs the sitting: the entry it is for (or, with none, a new dash)
  /// is ticked with the block's day, start and length. With `.finished` the task is completed on the block's day
  /// too (see `finish`), which drops the entries not ticked. A block that is ticked already writes only what is
  /// missing.
  public func completeBlock(_ blockID: BlockID, as outcome: StepOutcome, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    guard let taskID = placed.block.taskID, state.isOpen(taskID) else { throw .noBlock(blockID) }
    var events = try tickBlock(blockID, isDone: true, log: log)
    if outcome == .finished {
      events += try finish(taskID: taskID, today: placed.date, log: log + events)
    }
    return events
  }

  /// What the review does with a block that ended: ticks it as Done for now. A block of a task with a repeat rule
  /// finishes an occurrence of it on the block's day. A block that is ticked already writes nothing.
  public func confirmBlock(_ blockID: BlockID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    guard !placed.block.isDone, placed.block.taskID != nil else { return [] }
    return try completeBlock(blockID, as: .doneForNow, log: log)
  }

  /// The events that drop the entries of a task that are not ticked: what finishing it does to them.
  func dropOpenEntries(of taskID: TaskID, state: LibraryState, log: [EventEnvelope]) -> [EventEnvelope] {
    var events: [EventEnvelope] = []
    for entry in state.entries(of: taskID) where entry.isDone == false {
      let removed = EntryRemoved(taskID: taskID, entryID: entry.id)
      events.append(envelope(EventID(ids.next()), .entryRemoved(removed), log: log + events))
    }
    return events
  }
}
