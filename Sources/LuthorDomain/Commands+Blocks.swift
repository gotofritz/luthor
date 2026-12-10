extension Commands {
  /// Puts an untracked block, such as lunch, on the context's day. A blank title becomes "Break"; hours that
  /// do not fit in a day are refused.
  public func addBlock(
    title: String,
    hours: DayHours,
    for contextID: ContextID,
    on date: CalendarDate,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    try requireContext(contextID, in: libraryState(from: log))
    guard hours.isValid else { throw .invalidHours }
    let event = BlockSet(
      blockID: BlockID(ids.next()), contextID: contextID, date: date, start: hours.start, end: hours.end,
      taskID: nil, title: Self.blockTitle(title))
    return [envelope(EventID(ids.next()), .blockSet(event), log: log)]
  }

  /// Puts a block of the open task `taskID` on `date`, from `start` to `end` (minutes after midnight). The task may
  /// have several blocks on a day and blocks on several days. A task planned for no day is planned for this one.
  public func addBlock(
    forTask taskID: TaskID,
    on date: CalendarDate,
    start: Int,
    end: Int,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openTasks.first(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    guard DayHours(start: start, end: end).isValid else { throw .invalidHours }
    var events: [EventEnvelope] = []
    if state.scheduledDate(of: taskID) == nil {
      events += try schedule(taskID: taskID, on: date, log: log)
    }
    let entryID = try stepForNewBlock(of: taskID, state: state, events: &events, log: log)
    let block = BlockSet(
      blockID: BlockID(ids.next()), contextID: task.contextID, date: date, start: start, end: end, taskID: taskID,
      title: nil, entryID: entryID)
    events.append(envelope(EventID(ids.next()), .blockSet(block), log: log + events))
    return events
  }

  /// The entry a new block of `taskID` is for: none for a standalone task; for a task in steps mode or a series the
  /// first entry that is not ticked and has no block yet, or else a new one, "New Step" or "New instance", which it
  /// appends to `events`.
  private func stepForNewBlock(
    of taskID: TaskID, state: LibraryState, events: inout [EventEnvelope], log: [EventEnvelope]
  ) throws(CommandError) -> EntryID? {
    let mode = state.mode(of: taskID)
    guard mode != .standalone else { return nil }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    if let free = state.entries(of: taskID).first(where: { $0.isDone == false && !attached.contains($0.id) }) {
      return free.id
    }
    let entry = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: mode == .steps ? Self.newStepText : Self.newInstanceText,
      isDone: false)
    events.append(envelope(EventID(ids.next()), .entrySet(entry), log: log + events))
    return entry.entryID
  }

  /// What a step made for a block is called, until it is given another text.
  static let newStepText = "New Step"
  /// What an occurrence of a series made for a block is called, until it is given another text.
  static let newInstanceText = "New instance"

  /// Changes a block's times, and an untracked block's title; it stays on its context and day, and keeps its task.
  /// Changing nothing writes nothing.
  public func updateBlock(
    _ blockID: BlockID,
    title: String,
    start: Int,
    end: Int,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    guard let placed = libraryState(from: log).block(blockID) else { throw .noBlock(blockID) }
    guard DayHours(start: start, end: end).isValid else { throw .invalidHours }
    let block = placed.block
    let title = block.taskID == nil ? Self.blockTitle(title) : nil
    guard (title ?? block.title) != block.title || block.start != start || block.end != end else { return [] }
    let event = BlockSet(
      blockID: blockID, contextID: placed.contextID, date: placed.date, start: start, end: end, taskID: block.taskID,
      title: title, entryID: block.entryID)
    return [envelope(EventID(ids.next()), .blockSet(event), log: log)]
  }

  /// Takes a block off its day.
  public func removeBlock(_ blockID: BlockID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    guard libraryState(from: log).block(blockID) != nil else { throw .noBlock(blockID) }
    return [envelope(EventID(ids.next()), .blockRemoved(BlockRemoved(blockID: blockID)), log: log)]
  }

  /// Ticks a block as done, or unticks it. Setting it as it is writes nothing.
  public func tickBlock(_ blockID: BlockID, isDone: Bool, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard let placed = libraryState(from: log).block(blockID) else { throw .noBlock(blockID) }
    guard placed.block.isDone != isDone else { return [] }
    return [envelope(EventID(ids.next()), .blockTicked(BlockTicked(blockID: blockID, isDone: isDone)), log: log)]
  }

  /// The events that take the task's blocks on `date` off it.
  func removeBlocks(ofTask taskID: TaskID, on date: CalendarDate, log: [EventEnvelope]) -> [EventEnvelope] {
    var events: [EventEnvelope] = []
    for block in libraryState(from: log).blocks(of: taskID, on: date) {
      events.append(
        envelope(EventID(ids.next()), .blockRemoved(BlockRemoved(blockID: block.id)), log: log + events))
    }
    return events
  }

  private static func blockTitle(_ title: String) -> String {
    let title = trimmed(title)
    return title.isEmpty ? "Break" : title
  }
}
