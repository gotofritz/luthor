/// Matches an imported event to a task: the event is part of the schedule, not an external commitment, and this
/// is the task it is for. The link is keyed like the event (calendar ID, `UID`, occurrence), so importing the
/// event again keeps it; writing it again changes the task. Matching never creates a task.
public struct CalendarEventMatched: Equatable, Codable, Sendable {
  public let calendarID: String
  public let uid: String
  public let occurrence: String?
  public let taskID: TaskID

  public init(calendarID: String, uid: String, occurrence: String?, taskID: TaskID) {
    self.calendarID = calendarID
    self.uid = uid
    self.occurrence = occurrence
    self.taskID = taskID
  }
}

/// Takes the match off an imported event, which is an external commitment again. Ignored for an event that is not
/// matched.
public struct CalendarEventUnmatched: Equatable, Codable, Sendable {
  public let calendarID: String
  public let uid: String
  public let occurrence: String?

  public init(calendarID: String, uid: String, occurrence: String?) {
    self.calendarID = calendarID
    self.uid = uid
    self.occurrence = occurrence
  }
}
