// Repeating tasks: giving a task a rule, skipping one occurrence, and making the next task when one is done.
extension Commands {
  /// Makes the open task `taskID` repeat by `rule`, or with `nil` stops it repeating. A repeat needs a due date
  /// to count from, so a task with none is given `day` as a target date first, unless `day` is `nil`. Setting the rule the task has
  /// writes nothing.
  public func setRepeat(
    taskID: TaskID,
    to rule: RepeatRule?,
    dueIfNone day: CalendarDate?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    var events: [EventEnvelope] = []
    if rule != nil, let day, state.dueDate(of: taskID) == nil {
      let due = TaskDueSet(taskID: taskID, date: day, isHard: false)
      events.append(envelope(EventID(ids.next()), .taskDueSet(due), log: log))
    }
    if state.repeatRule(of: taskID) != rule {
      let event = TaskRepeatSet(taskID: taskID, rule: rule)
      events.append(envelope(EventID(ids.next()), .taskRepeatSet(event), log: log + events))
    }
    if rule != nil {
      events += repeatEntryEvents(of: taskID, log: log + events)
      if !events.isEmpty, state.scheduledDate(of: taskID) == nil {
        events += try planForNextEntry(of: taskID, log: log + events)
      }
    }
    return events
  }

  /// The entry of the next occurrence, dated by the due date, for a task that repeats and has none yet (or whose
  /// recurring date was taken off).
  private func repeatEntryEvents(of taskID: TaskID, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let due = state.dueDate(of: taskID)?.date else { return [] }
    guard let pending = state.nextEntry(of: taskID) else { return [newNextEntry(of: taskID, on: due, log: log)] }
    return pending.date == nil ? [movedEntry(pending, of: taskID, to: due, start: nil, log: log)] : []
  }

  /// Passes over this occurrence of the repeating open task `taskID`. A series is due by its rule as if it had been
  /// done on `today`, with no entry, and leaves its day. A repeating project has the next one made as if this one
  /// had been done on `today`, and is dropped. Gives up nothing else, so the series goes on.
  public func skip(taskID: TaskID, today: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard state.repeatRule(of: taskID) != nil else { throw .notRepeating(taskID) }
    if state.isRepeatingTask(taskID) { return try moveOn(taskID, from: today, isDone: false, state: state, log: log) }
    var events = recurrence(of: taskID, on: today, state: state, log: log)
    events.append(envelope(EventID(ids.next()), .taskDropped(TaskDropped(taskID: taskID)), log: log + events))
    return events
  }

  /// The event that makes the next project of the repeating project `taskID`, done or skipped on `today`; none for
  /// one that does not repeat, or whose next one exists already (it was reopened and done again). With no `today`
  /// it counts as done on its due date.
  func recurrence(
    of taskID: TaskID,
    on today: CalendarDate?,
    state: LibraryState,
    log: [EventEnvelope]
  ) -> [EventEnvelope] {
    let next = TaskID.recurring(after: taskID)
    guard let rule = state.repeatRule(of: taskID) else { return [] }
    let due = state.dueDate(of: taskID)?.date
    guard !state.wasEverTask(next), let completedOn = today ?? due else { return [] }
    let nextDue = rule.nextDue(after: due ?? completedOn, completedOn: completedOn, today: completedOn)
    let recurred = TaskRecurred(previous: taskID, next: next, due: nextDue)
    return [envelope(EventID(ids.next()), .taskRecurred(recurred), log: log)]
  }
}
