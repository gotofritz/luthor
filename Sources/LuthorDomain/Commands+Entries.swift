/// What a task's mode and its list of entries are edited with.
extension Commands {
  /// Gives the open task `taskID` a mode; the entries it has stay. A rule or the old ad hoc flag belongs to a
  /// series, so another mode stops them in the same command. The mode it has writes nothing.
  public func setMode(taskID: TaskID, to mode: TaskMode, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    let task = try entryTask(taskID, in: state)
    var events: [EventEnvelope] = []
    if mode != .series, state.repeatRule(of: taskID) != nil {
      let stopped = TaskRepeatSet(taskID: taskID, rule: nil)
      events.append(envelope(EventID(ids.next()), .taskRepeatSet(stopped), log: log))
    }
    if mode != .series, state.isAdHoc(taskID) {
      let ordinary = TaskAdHocSet(taskID: taskID, isAdHoc: false)
      events.append(envelope(EventID(ids.next()), .taskAdHocSet(ordinary), log: log + events))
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
  /// all of them: what is left out is cleared. Blank text is refused; changing nothing writes nothing.
  public func updateEntry(taskID: TaskID, to entry: TaskEntry, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let task = try entryTask(taskID, in: libraryState(from: log))
    guard let held = task.entries.first(where: { $0.id == entry.id }) else { throw .noEntry(entry.id) }
    let changed = TaskEntry(
      id: entry.id, text: try Self.entryText(entry.text), isDone: entry.isDone, date: entry.date,
      start: entry.start, minutes: try Self.entryMinutes(entry.minutes))
    guard changed != held else { return [] }
    let set = EntrySet(
      entryID: entry.id, taskID: taskID, text: changed.text, isDone: changed.isDone, date: changed.date,
      start: changed.start, minutes: changed.minutes)
    return [envelope(EventID(ids.next()), .entrySet(set), log: log)]
  }

  /// Ticks or unticks the entry `entryID` of the open task `taskID`. Ticking gives an entry with no day, start or
  /// minutes the times of the task's block on `today` that is not ticked yet, or else `today` and the time of day
  /// `atMinute` with no duration; an entry that has times keeps them. Unticking clears the times; a block stays as it is.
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
      times =
        hasTimes
        ? EntryTimes(date: held.date, start: held.start, minutes: held.minutes)
        : tickTimes(of: taskID, on: today, atMinute: atMinute, in: state)
    }
    let ticked = TaskEntry(
      id: entryID, text: held.text, isDone: done, date: times.date, start: times.start, minutes: times.minutes)
    return try updateEntry(taskID: taskID, to: ticked, log: log)
  }

  /// The day, start and minutes of what is done on `day`: the first block of the task that day not ticked yet, whose
  /// start and length it takes, or else the time of day `atMinute` with no duration.
  func tickTimes(of taskID: TaskID, on day: CalendarDate?, atMinute: Int?, in state: LibraryState) -> EntryTimes {
    guard let day else { return EntryTimes() }
    if let block = state.blocks(of: taskID, on: day).first(where: { !$0.isDone }) {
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
