/// Makes an open task repeat by `rule`, or with none stops it repeating.
public struct TaskRepeatSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The rule from now on; `nil` stops the repeat.
  public let rule: RepeatRule?

  public init(taskID: TaskID, rule: RepeatRule?) {
    self.taskID = taskID
    self.rule = rule
  }
}

/// Makes `next` a copy of `previous` as it is at that point in the replay, due on `due`: the same title, notes,
/// project, priority, estimate, tags and rule, and the kind of due date it had. Not copied: the day it was planned
/// for, a delegation and the time logged. Ignored when `next` exists already or `previous` does not.
public struct TaskRecurred: Equatable, Codable, Sendable {
  public let previous: TaskID
  public let next: TaskID
  public let due: CalendarDate

  public init(previous: TaskID, next: TaskID, due: CalendarDate) {
    self.previous = previous
    self.next = next
    self.due = due
  }
}

/// No longer written (a series has no schedule instead): makes an open task ad hoc, or with `false` an ordinary task again. An ad hoc task has no schedule: once done, the
/// next one is made at once (`TaskRecycled`), to wait in a pool until it is pulled into a day.
public struct TaskAdHocSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let isAdHoc: Bool

  public init(taskID: TaskID, isAdHoc: Bool) {
    self.taskID = taskID
    self.isAdHoc = isAdHoc
  }
}

/// No longer written: makes `next` a copy of the ad hoc task `previous` as it is at that point in the replay, as `TaskRecurred` does
/// but with no due date: the same title, notes, project, priority, estimate and tags, and ad hoc itself. Ignored
/// when `next` exists already or `previous` does not.
public struct TaskRecycled: Equatable, Codable, Sendable {
  public let previous: TaskID
  public let next: TaskID

  public init(previous: TaskID, next: TaskID) {
    self.previous = previous
    self.next = next
  }
}
