extension Commands {
  /// Gives the open task `taskID` a due date, a hard deadline or a target date, or with `nil` clears it. The
  /// due date it has writes nothing. Moving the date keeps the time of day the task is due at; clearing it
  /// clears the time too.
  public func setDue(
    taskID: TaskID,
    to date: CalendarDate?,
    isHard: Bool,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    let due = date.map { DueDate(date: $0, isHard: isHard, minute: state.dueDate(of: taskID)?.minute) }
    guard state.dueDate(of: taskID) != due else { return [] }
    let event = TaskDueSet(taskID: taskID, date: date, isHard: due?.isHard ?? false, minute: due?.minute)
    return [envelope(EventID(ids.next()), .taskDueSet(event), log: log)]
  }
}

extension Commands {
  /// Holds the open task `taskID` back until `date`, or with `nil` clears it. The start date it has writes nothing.
  public func setDeferUntil(
    taskID: TaskID,
    to date: CalendarDate?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard state.deferUntil(of: taskID) != date else { return [] }
    let event = TaskDeferUntilSet(taskID: taskID, date: date)
    return [envelope(EventID(ids.next()), .taskDeferUntilSet(event), log: log)]
  }
}

extension Commands {
  /// Sets the time of day, in minutes after midnight, the open task `taskID` is due at, on the due date it has, or
  /// with `nil` clears it. A task with no due date has nothing to put a time on. The time it has writes nothing.
  public func setDueTime(taskID: TaskID, to minute: Int?, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard let due = state.dueDate(of: taskID) else { throw .noDueDate(taskID) }
    if let minute, !(0..<DueDate.minutesInDay).contains(minute) { throw .invalidHours }
    guard due.minute != minute else { return [] }
    let event = TaskDueSet(taskID: taskID, date: due.date, isHard: due.isHard, minute: minute)
    return [envelope(EventID(ids.next()), .taskDueSet(event), log: log)]
  }
}
