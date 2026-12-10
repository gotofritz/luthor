/// Plans a task for a day. Scheduling it again moves it: the task keeps its identity.
public struct TaskScheduled: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let date: CalendarDate

  public init(taskID: TaskID, date: CalendarDate) {
    self.taskID = taskID
    self.date = date
  }
}

/// Takes a task off the day it was planned for.
public struct TaskUnscheduled: Equatable, Codable, Sendable {
  public let taskID: TaskID

  public init(taskID: TaskID) {
    self.taskID = taskID
  }
}

/// Sets the manual order of one context's plan for a day. Tasks planned for the day after it follow it;
/// tasks it names that are no longer planned for the day are skipped.
public struct DayPlanOrdered: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  public let taskIDs: [TaskID]

  public init(contextID: ContextID, date: CalendarDate, taskIDs: [TaskID]) {
    self.contextID = contextID
    self.date = date
    self.taskIDs = taskIDs
  }
}

/// Sets the minutes one context had on a day, in place of the weekday's capacity. No longer written or read: the
/// event stays in old logs and replays to nothing, as the format is frozen.
public struct DayCapacitySet: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  /// The capacity of the day before the buffer; `nil` falls back to the weekday's.
  public let minutes: Int?

  public init(contextID: ContextID, date: CalendarDate, minutes: Int?) {
    self.contextID = contextID
    self.date = date
    self.minutes = minutes
  }
}

/// Set the hours one context worked on a day, in minutes after midnight. No longer written or read: the event
/// stays in old logs and replays to nothing, as the format is frozen.
public struct DayHoursSet: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  /// The minute the day starts at; `nil` with `end` falls back to the weekday's hours.
  public let start: Int?
  /// The minute the day ends at.
  public let end: Int?

  public init(contextID: ContextID, date: CalendarDate, start: Int?, end: Int?) {
    self.contextID = contextID
    self.date = date
    self.start = start
    self.end = end
  }
}

/// Sets the minute after midnight a task planned for `date` starts at, in place of following the tasks
/// before it; with none clears it. It only holds while the task is planned for that day.
public struct TaskStartSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let date: CalendarDate
  public let minute: Int?

  public init(taskID: TaskID, date: CalendarDate, minute: Int?) {
    self.taskID = taskID
    self.date = date
    self.minute = minute
  }

  /// The event that clears the start of a task on a day.
  static func cleared(_ taskID: TaskID, on date: CalendarDate) -> TaskStartSet {
    TaskStartSet(taskID: taskID, date: date, minute: nil)
  }
}

/// Hands an open task to someone else. It leaves the day it was planned for and stays open: delegating
/// never completes or drops it.
public struct TaskDelegated: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// Who has the task now; written to the log as `to`.
  public let person: String
  /// The day it was handed over.
  public let since: CalendarDate
  /// The day it comes back to the candidates; `nil` until it is reclaimed.
  public let followUpDate: CalendarDate?

  public init(taskID: TaskID, to person: String, since: CalendarDate, followUpDate: CalendarDate?) {
    self.taskID = taskID
    self.person = person
    self.since = since
    self.followUpDate = followUpDate
  }

  private enum CodingKeys: String, CodingKey {
    case taskID, since, followUpDate
    case person = "to"
  }
}

/// Takes a delegated task back.
public struct TaskReclaimed: Equatable, Codable, Sendable {
  public let taskID: TaskID

  public init(taskID: TaskID) {
    self.taskID = taskID
  }
}

/// Gives up an open item: it leaves every list, without being completed, together with the items open in it.
/// Reopening it brings them all back.
public struct TaskDropped: Equatable, Codable, Sendable {
  public let taskID: TaskID

  public init(taskID: TaskID) {
    self.taskID = taskID
  }
}

/// Holds an open task back until a start date, or with none clears it. Until that day the task is no candidate
/// for Today's plan (nor in its ad hoc pool); the tasks in a project held back wait with it. A start date never
/// plans a task for a day, and a task already planned for one stays on that plan.
public struct TaskDeferUntilSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The first day the task may be planned; `nil` clears it.
  public let date: CalendarDate?

  public init(taskID: TaskID, date: CalendarDate?) {
    self.taskID = taskID
    self.date = date
  }
}

/// Gives an open task a due date, or with none clears it. A hard deadline surfaces in Today's candidates once
/// it is due, ahead of tasks of its priority; a target date only shows on the task's card and the calendar.
/// A due date never plans a task for a day.
public struct TaskDueSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The due date from now on; `nil` clears it.
  public let date: CalendarDate?
  /// Whether `date` is a hard deadline, not a target date; `false` when there is no date.
  public let isHard: Bool
  /// The minute after midnight the item is due at, if it has a time as well as a day; `nil` for none, and for
  /// every event written before it existed.
  public let minute: Int?

  public init(taskID: TaskID, date: CalendarDate?, isHard: Bool, minute: Int? = nil) {
    self.taskID = taskID
    self.date = date
    self.isHard = isHard
    self.minute = minute
  }
}
