/// What ticking a block of a task in steps mode does to the task.
public enum StepOutcome: Equatable, Sendable {
  /// The step is logged and the task stays open.
  case doneForNow
  /// The step is logged and the task is completed, which drops the steps not ticked.
  case finished
}

// Ticking a block that is for a step: the step is ticked with the block's times, and the task either stays open or
// is finished. In its own file (SwiftLint file_length) rather than suppressed.
extension LibraryState {
  /// What ticking the block does unless the user says otherwise: Finished for a block of a standalone task or of the
  /// last step that is not ticked, Done for now for any other step and for a series.
  public func defaultOutcome(ofBlock blockID: BlockID) -> StepOutcome {
    guard let block = block(blockID)?.block, let taskID = block.taskID else { return .finished }
    switch mode(of: taskID) {
    case .standalone:
      return .finished
    case .series:
      return .doneForNow
    case .steps:
      let others = entries(of: taskID).filter { $0.isDone == false && $0.id != block.entryID }
      return others.isEmpty ? .finished : .doneForNow
    }
  }
}

extension Commands {
  /// Ticks the block `blockID` of an open task and logs what was done: the step it is for (or, with none, a new step)
  /// is ticked with the block's day, start and length. With `.finished` a task in steps mode is completed on the
  /// block's day and the steps not ticked are dropped; a series only ever has the occurrence ticked, and a
  /// standalone task is completed. A block that is ticked already writes only what is missing.
  public func completeBlock(_ blockID: BlockID, as outcome: StepOutcome, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    let block = placed.block
    guard let taskID = block.taskID, state.isOpen(taskID) else { throw .noBlock(blockID) }
    var events: [EventEnvelope] = []
    if !block.isDone {
      events.append(envelope(EventID(ids.next()), .blockTicked(BlockTicked(blockID: blockID, isDone: true)), log: log))
    }
    let mode = state.mode(of: taskID)
    if mode != .standalone {
      events.append(tickedEntry(for: block, on: placed.date, mode: mode, state: state, log: log + events))
    }
    if outcome == .finished, mode != .series {
      events += try complete(taskID: taskID, today: placed.date, log: log + events)
    }
    return events
  }

  /// What the review does with a block that ended: ticks it as its default outcome says (see
  /// `LibraryState.defaultOutcome(ofBlock:)`). A block of a series finishes an occurrence of it on the block's day. A block
  /// that is ticked already writes nothing.
  public func confirmBlock(_ blockID: BlockID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    guard !placed.block.isDone, let taskID = placed.block.taskID else { return [] }
    if state.mode(of: taskID) == .series {
      return try complete(taskID: taskID, today: placed.date, log: log)
    }
    return try completeBlock(blockID, as: state.defaultOutcome(ofBlock: blockID), log: log)
  }

  /// The event that ticks the entry the block is for with the block's times, or adds a ticked one when it is for none.
  private func tickedEntry(
    for block: DayBlock, on day: CalendarDate, mode: TaskMode, state: LibraryState, log: [EventEnvelope]
  ) -> EventEnvelope {
    let taskID = block.taskID ?? TaskID("")
    let held = state.entries(of: taskID).first { $0.id == block.entryID }
    let set = EntrySet(
      entryID: held?.id ?? EntryID(ids.next()), taskID: taskID,
      text: held?.text ?? (mode == .steps ? Self.newStepText : Self.newInstanceText), isDone: true, date: day,
      start: block.start, minutes: block.end - block.start)
    return envelope(EventID(ids.next()), .entrySet(set), log: log)
  }

  /// The events that drop the steps of a task in steps mode that are not ticked: what finishing it does to them.
  func dropOpenSteps(of taskID: TaskID, state: LibraryState, log: [EventEnvelope]) -> [EventEnvelope] {
    guard state.mode(of: taskID) == .steps else { return [] }
    var events: [EventEnvelope] = []
    for entry in state.entries(of: taskID) where entry.isDone == false {
      let removed = EntryRemoved(taskID: taskID, entryID: entry.id)
      events.append(envelope(EventID(ids.next()), .entryRemoved(removed), log: log + events))
    }
    return events
  }
}
