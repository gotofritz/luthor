// Sessions are gone: a split or a stop of a task under way now makes a step, a task of its own (see
// `TaskSplitOff`). These two events are no longer written or read, but stay a known type so a log that holds them
// still opens and Repair Log does not take them for damage.

/// No longer written or read: a stretch of a planned task's day set apart from the rest of it.
public struct TaskSessionSet: Equatable, Codable, Sendable {
  public let sessionID: SessionID
  public let taskID: TaskID
  public let date: CalendarDate
  public let start: Int
  public let minutes: Int

  public init(sessionID: SessionID, taskID: TaskID, date: CalendarDate, start: Int, minutes: Int) {
    self.sessionID = sessionID
    self.taskID = taskID
    self.date = date
    self.start = start
    self.minutes = minutes
  }
}

/// No longer written or read: gives a session's minutes back to the task's own block.
public struct TaskSessionRemoved: Equatable, Codable, Sendable {
  public let sessionID: SessionID

  public init(sessionID: SessionID) {
    self.sessionID = sessionID
  }
}
