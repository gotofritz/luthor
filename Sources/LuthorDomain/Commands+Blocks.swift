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
  /// have several blocks on a day and blocks on several days. A task planned for no day is planned for this one, and
  /// a repeating task is planned for the day of the block, which takes its next entry there.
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
    if state.mode(of: taskID) == .standalone, state.blocks(of: taskID).contains(where: { !$0.block.isDone }) {
      throw .standaloneHasBlock(taskID)
    }
    var events: [EventEnvelope] = []
    if state.scheduledDate(of: taskID) == nil {
      events += try schedule(taskID: taskID, on: date, log: log)
    } else if state.isMultiple(taskID), state.repeatRule(of: taskID) != nil, state.nextEntry(of: taskID) != nil {
      events += try plan(taskID: taskID, on: date, leavingBlocks: true, log: log)
    }
    let entryID = try stepForNewBlock(
      of: taskID, at: (date, start), state: state, events: &events, log: log)
    let block = BlockSet(
      blockID: BlockID(ids.next()), contextID: task.contextID, date: date, start: start, end: end, taskID: taskID,
      title: nil, entryID: entryID)
    events.append(envelope(EventID(ids.next()), .blockSet(block), log: log + events))
    return events + syncDue(of: taskID, log: log + events)
  }

  /// Takes the completed standalone task `taskID` on, as Add Another Block does on its done block: the task becomes
  /// multiple, what was done becomes the first entry of its History (ticked, with the day it was done and, from its
  /// block `doneBlock` if it has one, the start and length, the block being that entry's), it is reopened, and a new
  /// unticked entry gets a block on `date` at `hours`. One command, so one step to undo.
  public func addBlockToCompleted(
    taskID: TaskID, doneBlock: BlockID?, on date: CalendarDate, hours: DayHours, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.completedTasks.contains(where: { $0.item.id == taskID && $0.isReopenable }),
      state.storedMode(of: taskID) == .standalone, state.repeatRule(of: taskID) == nil
    else { throw .noCompletedTask(taskID) }
    guard hours.isValid else { throw .invalidHours }
    let placed = doneBlock.flatMap { state.block($0) }.flatMap { $0.block.taskID == taskID ? $0 : nil }
    let first = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: Self.occurrenceText, isDone: true,
      date: placed?.date ?? state.completedDays[taskID], start: placed?.block.start,
      minutes: placed.map { $0.block.end - $0.block.start })
    var events = [
      envelope(EventID(ids.next()), .taskModeSet(TaskModeSet(taskID: taskID, mode: .multiple)), log: log),
      envelope(EventID(ids.next()), .entrySet(first), log: log),
    ]
    if let placed {
      let linked = BlockSet(
        blockID: placed.block.id, contextID: placed.contextID, date: placed.date, start: placed.block.start,
        end: placed.block.end, taskID: taskID, title: nil, entryID: first.entryID,
        sizedByHand: placed.block.isSizedByHand ? true : nil)
      events.append(envelope(EventID(ids.next()), .blockSet(linked), log: log + events))
    }
    events.append(envelope(EventID(ids.next()), .taskReopened(TaskReopened(taskID: taskID)), log: log + events))
    return try events
      + addBlock(forTask: taskID, on: date, start: hours.start, end: hours.end, log: log + events)
  }

  /// The entry a new block of `taskID` is for: none for a standalone task; for a multiple task the first entry that is
  /// not ticked and has no block yet, which takes the block's day and start, or else a new one, a dash, which it
  /// appends to `events`.
  private func stepForNewBlock(
    of taskID: TaskID, at place: (date: CalendarDate, start: Int), state: LibraryState,
    events: inout [EventEnvelope], log: [EventEnvelope]
  ) throws(CommandError) -> EntryID? {
    let mode = state.mode(of: taskID)
    guard mode != .standalone else { return nil }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    if let free = state.entries(of: taskID).first(where: { $0.isDone != true && !attached.contains($0.id) }) {
      events.append(movedEntry(free, of: taskID, to: place.date, start: place.start, log: log + events))
      return free.id
    }
    let entry = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: Self.newStepText,
      isDone: false, date: place.date, start: place.start)
    events.append(envelope(EventID(ids.next()), .entrySet(entry), log: log + events))
    return entry.entryID
  }

  /// What a step made for a block is called, until it is given another text.
  static let newStepText = "-"
  /// What an occurrence of a series made for a block is called, until it is given another text.
  static let newInstanceText = "-"

  /// Changes a block's times, and an untracked block's title; it stays on its context and day, and keeps its task.
  /// A task's block given a length other than the one it has is marked as sized by hand, unless the length is the
  /// task's estimate. Changing nothing writes nothing.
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
    var byHand = block.isSizedByHand
    if let taskID = block.taskID, block.end - block.start != end - start {
      byHand = end - start != estimatedLength(of: taskID, in: libraryState(from: log))
    }
    let event = BlockSet(
      blockID: blockID, contextID: placed.contextID, date: placed.date, start: start, end: end, taskID: block.taskID,
      title: title, entryID: block.entryID, sizedByHand: byHand ? true : nil)
    var events = [envelope(EventID(ids.next()), .blockSet(event), log: log)]
    // A ticked block logged its times on the entry it is for, and the log follows the block.
    if let taskID = block.taskID, let entryID = block.entryID,
      let held = libraryState(from: log).entries(of: taskID).first(where: { $0.id == entryID })
    {
      let ticked = held.isDone == true
      let set = EntrySet(
        entryID: entryID, taskID: taskID, text: held.text, isDone: held.isDone, date: placed.date, start: start,
        minutes: ticked ? end - start : held.minutes)
      if ticked || held.date != placed.date || held.start != start {
        events.append(envelope(EventID(ids.next()), .entrySet(set), log: log + events))
        events += syncDue(of: taskID, log: log + events)
      }
    }
    return events
  }

  /// Takes a block off its day. The step or occurrence made for it, if it is still just a dash, is
  /// not ticked and has no other block, goes with it; any other entry stays on the list.
  public func removeBlock(_ blockID: BlockID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    var events = [envelope(EventID(ids.next()), .blockRemoved(BlockRemoved(blockID: blockID)), log: log)]
    if let taskID = placed.block.taskID, let entryID = placed.block.entryID,
      let entry = state.entries(of: taskID).first(where: { $0.id == entryID }), entry.isDone != true,
      entry.text == Self.newStepText || entry.text == Self.newInstanceText, state.repeatRule(of: taskID) == nil,
      !state.blocks(of: taskID).contains(where: { $0.block.id != blockID && $0.block.entryID == entryID })
    {
      let removed = EntryRemoved(taskID: taskID, entryID: entryID)
      events.append(envelope(EventID(ids.next()), .entryRemoved(removed), log: log + events))
    }
    return events
  }

  /// Ticks a block as done, or unticks it. The step or occurrence the block is for follows: ticked with the block's
  /// day, start and length, or unticked with its times cleared; no entry is ever added. Setting it as it is writes
  /// nothing.
  /// A task with a repeat rule finishes the occurrence the block is for when it is ticked: the next entry is made from
  /// the rule, counted from the day of the block, and the due date follows.
  public func tickBlock(_ blockID: BlockID, isDone: Bool, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    var events = try tickBlockOnly(blockID, isDone: isDone, log: log)
    let state = libraryState(from: log)
    if isDone, let placed = state.block(blockID), let taskID = placed.block.taskID, !placed.block.isDone,
      state.repeatRule(of: taskID) != nil
    {
      events += advanceOccurrence(of: taskID, doneOn: placed.date, log: log + events)
    }
    return events
  }

  /// Ticks or unticks a block and its entry alone, with nothing made for a repeat.
  func tickBlockOnly(_ blockID: BlockID, isDone: Bool, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let placed = state.block(blockID) else { throw .noBlock(blockID) }
    let block = placed.block
    var events: [EventEnvelope] = []
    if block.isDone != isDone {
      events.append(
        envelope(EventID(ids.next()), .blockTicked(BlockTicked(blockID: blockID, isDone: isDone)), log: log))
    }
    if let taskID = block.taskID, let entryID = block.entryID,
      let held = state.entries(of: taskID).first(where: { $0.id == entryID })
    {
      // Ticked, the entry has the block's day, start and length; not ticked it keeps the block's day and start, which
      // the two share.
      let times =
        isDone
        ? EntryTimes(date: placed.date, start: block.start, minutes: block.end - block.start)
        : EntryTimes(date: placed.date, start: block.start, minutes: nil)
      let ticked = TaskEntry(
        id: entryID, text: held.text, isDone: isDone, date: times.date, start: times.start, minutes: times.minutes)
      if ticked != held {
        let set = EntrySet(
          entryID: entryID, taskID: taskID, text: held.text, isDone: isDone, date: times.date, start: times.start,
          minutes: times.minutes)
        events.append(envelope(EventID(ids.next()), .entrySet(set), log: log + events))
      }
    }
    return events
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
