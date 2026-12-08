extension Commands {
  /// Gives the open task `taskID` a due date, a hard deadline or a target date, or with `nil` clears it. The
  /// due date it has writes nothing.
  public func setDue(
    taskID: TaskID,
    to date: CalendarDate?,
    isHard: Bool,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    let due = date.map { DueDate(date: $0, isHard: isHard) }
    guard state.dueDate(of: taskID) != due else { return [] }
    let event = TaskDueSet(taskID: taskID, date: date, isHard: due?.isHard ?? false)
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
