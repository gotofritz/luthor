/// Sets the minutes spent on a task on one day, as the user entered them by hand. Logging again for the same
/// task and day replaces the minutes; none (or zero) clears them.
public struct TaskTimeLogged: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let date: CalendarDate
  /// The minutes the task took on that day; `nil` clears them.
  public let minutes: Int?

  public init(taskID: TaskID, date: CalendarDate, minutes: Int?) {
    self.taskID = taskID
    self.date = date
    self.minutes = minutes
  }
}

/// Sets the minutes one context spent on one day on work that was not in the plan. Logging again for the same
/// context and day replaces the minutes; none (or zero) clears them.
public struct UnplannedTimeLogged: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  /// The unplanned minutes of the day; `nil` clears them.
  public let minutes: Int?

  /// `contextID` is `viewID` in the log: the event format is frozen, so the name on the wire stays.
  private enum CodingKeys: String, CodingKey {
    case date, minutes
    case contextID = "viewID"
  }

  public init(contextID: ContextID, date: CalendarDate, minutes: Int?) {
    self.contextID = contextID
    self.date = date
    self.minutes = minutes
  }
}

/// Closes the review of one context's day, with a one-line note. Reviewing the day again replaces the note.
public struct DayReviewed: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  /// What the day taught, in one line; long reflection belongs in a notes app. `nil` for none.
  public let note: String?

  /// `contextID` is `viewID` in the log: the event format is frozen, so the name on the wire stays.
  private enum CodingKeys: String, CodingKey {
    case date, note
    case contextID = "viewID"
  }

  public init(contextID: ContextID, date: CalendarDate, note: String?) {
    self.contextID = contextID
    self.date = date
    self.note = note
  }
}
