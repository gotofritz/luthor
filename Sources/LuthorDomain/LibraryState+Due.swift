/// When a task is due. A hard deadline surfaces in Today's candidates once it is due, ahead of tasks of its
/// priority; a target date is only shown, on the card and the calendar.
public struct DueDate: Equatable, Sendable, Codable {
  public let date: CalendarDate
  /// Whether `date` is a hard deadline, not a target date.
  public let isHard: Bool
  /// The minute after midnight it is due at; `nil` when it is due on the day with no time.
  public let minute: Int?

  /// The minutes in a day: a due time is one before this.
  public static let minutesInDay = 24 * 60

  /// The time a due date with no time is taken to be due at: 09:00.
  public static let defaultMinute = 9 * 60

  /// The minute after midnight it is due at: its own time, or `defaultMinute` for one with none.
  public var timeOfDay: Int { minute ?? Self.defaultMinute }

  public init(date: CalendarDate, isHard: Bool, minute: Int? = nil) {
    self.date = date
    self.isHard = isHard
    self.minute = minute
  }
}

extension LibraryState {
  /// Ignores a dropped item. A time outside the day is left out, and the date stays.
  mutating func setDue(_ due: TaskDueSet) {
    guard requireExisting(due.taskID) else { return }
    let minute = due.minute.flatMap { (0..<DueDate.minutesInDay).contains($0) ? $0 : nil }
    dueDates[due.taskID] = due.date.map { DueDate(date: $0, isHard: due.isHard, minute: minute) }
  }

  /// The day the item is held back until by its own start date; `nil` if it has none.
  public func deferUntil(of taskID: TaskID) -> CalendarDate? {
    deferDates[taskID]
  }

  /// The first day the item may be planned: the latest start date among its own and its ancestors', so the
  /// tasks of a project held back wait with it. `nil` if none holds it back.
  public func effectiveDeferUntil(of taskID: TaskID) -> CalendarDate? {
    var latest: CalendarDate?
    var current: TaskID? = taskID
    var visited: Set<TaskID> = []
    while let id = current, visited.insert(id).inserted {
      if let day = deferDates[id], latest.map({ day > $0 }) ?? true { latest = day }
      current = items[id]?.item.parentID
    }
    return latest
  }

  /// Whether a start date keeps the item off the plan of `day`.
  func isHeldBack(_ taskID: TaskID, on day: CalendarDate) -> Bool {
    effectiveDeferUntil(of: taskID).map { $0 > day } ?? false
  }

  /// Ignores an item that does not exist.
  mutating func setDeferUntil(_ event: TaskDeferUntilSet) {
    guard requireExisting(event.taskID) else { return }
    deferDates[event.taskID] = event.date
  }

  /// When the item is due by its own due date; `nil` if it has none.
  public func dueDate(of taskID: TaskID) -> DueDate? {
    dueDates[taskID]
  }

  /// When the item is due for ranking: its own due date, else the nearest ancestor's, hard or target as set
  /// there. A hard deadline on a project so ranks the tasks in it. The calendar shows a date only on the item
  /// that carries it.
  public func effectiveDueDate(of taskID: TaskID) -> DueDate? {
    var current: TaskID? = taskID
    var visited: Set<TaskID> = []
    while let id = current, visited.insert(id).inserted {
      if let due = dueDates[id] { return due }
      current = items[id]?.item.parentID
    }
    return nil
  }
}
