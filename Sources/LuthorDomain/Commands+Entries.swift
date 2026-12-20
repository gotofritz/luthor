/// What a task's mode and its list of entries are edited with.
extension Commands {
  /// Gives the open task `taskID` a mode; the entries it has stay. A rule belongs to a series, so another mode stops
  /// it in the same command. The mode it has writes nothing. A standalone task that was done can be made multiple too,
  /// and starts its History with an entry ticked on the day it was done (an open one adds none).
  public func setMode(taskID: TaskID, to mode: TaskMode, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    if mode == .multiple, state.openItem(taskID) == nil, let done = state.existingTask(taskID), done.mode == .standalone
    {
      let first = EntrySet(
        entryID: EntryID(ids.next()), taskID: taskID, text: Self.occurrenceText, isDone: true,
        date: state.completedDays[taskID])
      let events = [envelope(EventID(ids.next()), .taskModeSet(TaskModeSet(taskID: taskID, mode: mode)), log: log)]
      return events + [envelope(EventID(ids.next()), .entrySet(first), log: log + events)]
    }
    let task = try entryTask(taskID, in: state)
    var events: [EventEnvelope] = []
    if mode == .standalone, state.repeatRule(of: taskID) != nil {
      let stopped = TaskRepeatSet(taskID: taskID, rule: nil)
      events.append(envelope(EventID(ids.next()), .taskRepeatSet(stopped), log: log))
    }
    if task.mode != mode {
      let set = TaskModeSet(taskID: taskID, mode: mode)
      events.append(envelope(EventID(ids.next()), .taskModeSet(set), log: log + events))
    }
    return events
  }

  /// Adds an entry after the others on the list of the open task `taskID`. Blank text is refused.
  public func addEntry(
    taskID: TaskID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil, start: Int? = nil,
    minutes: Int? = nil, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    _ = try entryTask(taskID, in: libraryState(from: log))
    let set = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: try Self.entryText(text), isDone: isDone, date: date,
      start: start, minutes: try Self.entryMinutes(minutes))
    return [envelope(EventID(ids.next()), .entrySet(set), log: log)]
  }

  /// Gives the entry with the ID of `entry` on the list of the open task `taskID` this text, tick, day, start and minutes,
  /// all of them: what is left out is cleared. Blank text is refused; changing nothing writes nothing. An entry that
  /// has a block ticks it and unticks it with its own tick.
  public func updateEntry(taskID: TaskID, to entry: TaskEntry, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let task = try entryTask(taskID, in: libraryState(from: log))
    guard let held = task.entries.first(where: { $0.id == entry.id }) else { throw .noEntry(entry.id) }
    let changed = TaskEntry(
      id: entry.id, text: try Self.entryText(entry.text), isDone: entry.isDone, date: entry.date,
      start: entry.start, minutes: try Self.entryMinutes(entry.minutes))
    var events: [EventEnvelope] = []
    if changed != held {
      let set = EntrySet(
        entryID: entry.id, taskID: taskID, text: changed.text, isDone: changed.isDone, date: changed.date,
        start: changed.start, minutes: changed.minutes)
      events.append(envelope(EventID(ids.next()), .entrySet(set), log: log))
    }
    let state = libraryState(from: log)
    for placed in state.blocks(of: taskID) where placed.block.entryID == entry.id {
      if placed.block.isDone != (changed.isDone == true) {
        let ticked = BlockTicked(blockID: placed.block.id, isDone: changed.isDone == true)
        events.append(envelope(EventID(ids.next()), .blockTicked(ticked), log: log + events))
      }
      events += blockFollowing(changed, placed: placed, taskID: taskID, log: log + events)
    }
    if held.isDone != true, changed.isDone == true, state.repeatRule(of: taskID) != nil {
      events += advanceOccurrence(of: taskID, doneOn: changed.date, log: log + events)
    } else {
      events += syncDue(of: taskID, log: log + events)
    }
    return events
  }

  /// The event that puts the block of an entry on the day and start the entry was given, while it is not ticked: the
  /// two share them. The block keeps its length.
  private func blockFollowing(
    _ entry: TaskEntry, placed: (date: CalendarDate, block: DayBlock), taskID: TaskID, log: [EventEnvelope]
  ) -> [EventEnvelope] {
    guard entry.isDone != true, let date = entry.date, !placed.block.isDone,
      date != placed.date || (entry.start.map { $0 != placed.block.start } ?? false)
    else { return [] }
    let start = entry.start ?? placed.block.start
    let moved = BlockSet(
      blockID: placed.block.id,
      contextID: libraryState(from: log).block(placed.block.id)?.contextID ?? ContextID.default,
      date: date, start: start, end: min(start + placed.block.end - placed.block.start, DayHours.latest),
      taskID: taskID, title: nil, entryID: entry.id, sizedByHand: placed.block.isSizedByHand ? true : nil)
    return [envelope(EventID(ids.next()), .blockSet(moved), log: log)]
  }

  /// Ticks or unticks the entry `entryID` of the open task `taskID`. Ticking an entry that has a block gives it the
  /// block's day, start and length and ticks the block; unticking clears the times and unticks the block. Ticking
  /// a plain entry with no day, start or minutes gives it the times of a block of the task on `today` that is for
  /// no entry and not ticked yet, or else `today` and the time of day `atMinute` with no duration; an entry that
  /// has times keeps them.
  public func setEntry(
    taskID: TaskID, entryID: EntryID, done: Bool, today: CalendarDate? = nil, atMinute: Int? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let task = try entryTask(taskID, in: state)
    guard let held = task.entries.first(where: { $0.id == entryID }) else { throw .noEntry(entryID) }
    var times = EntryTimes()
    if done {
      let hasTimes = held.date != nil || held.start != nil || held.minutes != nil
      if let linked = state.blocks(of: taskID).first(where: { $0.block.entryID == entryID }) {
        times = EntryTimes(
          date: linked.date, start: linked.block.start, minutes: linked.block.end - linked.block.start)
      } else if hasTimes {
        times = EntryTimes(date: held.date, start: held.start, minutes: held.minutes)
      } else {
        times = tickTimes(of: taskID, on: today, atMinute: atMinute, linked: false, in: state)
      }
    }
    let ticked = TaskEntry(
      id: entryID, text: held.text, isDone: done, date: times.date, start: times.start, minutes: times.minutes)
    return try updateEntry(taskID: taskID, to: ticked, log: log)
  }

  /// The day, start and minutes of what is done on `day`: the first block of the task that day not ticked yet, whose
  /// start and length it takes (with `linked` false, only one that is for no entry), or else the time of day
  /// `atMinute` with no duration.
  func tickTimes(
    of taskID: TaskID, on day: CalendarDate?, atMinute: Int?, linked: Bool = true, in state: LibraryState
  ) -> EntryTimes {
    guard let day else { return EntryTimes() }
    if let block = state.blocks(of: taskID, on: day).first(where: { !$0.isDone && (linked || $0.entryID == nil) }) {
      return EntryTimes(date: day, start: block.start, minutes: block.end - block.start)
    }
    return EntryTimes(date: day, start: atMinute, minutes: atMinute == nil ? nil : 0)
  }

  /// Takes the entry `entryID` off the list of the open task `taskID`.
  public func removeEntry(taskID: TaskID, entryID: EntryID, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let task = try entryTask(taskID, in: libraryState(from: log))
    guard task.entries.contains(where: { $0.id == entryID }) else { throw .noEntry(entryID) }
    return [envelope(EventID(ids.next()), .entryRemoved(EntryRemoved(taskID: taskID, entryID: entryID)), log: log)]
  }

  private func entryTask(_ taskID: TaskID, in state: LibraryState) throws(CommandError) -> TaskItem {
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    return task
  }

  private static func entryText(_ text: String) throws(CommandError) -> String {
    let trimmed = trimmed(text)
    guard !trimmed.isEmpty else { throw .blankEntry }
    return trimmed
  }

  /// Minutes spent as given, or refused when they are below zero.
  static func entryMinutes(_ minutes: Int?) throws(CommandError) -> Int? {
    guard (minutes ?? 0) >= 0 else { throw .negativeMinutes }
    return minutes
  }
}

/// The day, start (minutes after midnight) and minutes an entry is given when it is ticked.
struct EntryTimes: Equatable {
  var date: CalendarDate?
  var start: Int?
  var minutes: Int?
}
