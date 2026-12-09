import LuthorDomain

// Due dates and the calendar: the days around today with their marks, the day picked on it, and giving a task
// a due date or a start date. In its own file (SwiftLint file_length) rather than suppressed.
extension LibraryViewModel {
  /// How many days before today, and after it, the calendar lists.
  static let calendarDaysBefore = 60
  static let calendarDaysAfter = 365

  /// Picks a day on the calendar, which lists its tasks, with no task selected.
  public func showCalendarDay(_ date: CalendarDate) {
    calendarDate = date
    selection = nil
    editingCard = nil
    newItem = nil
    present()
  }

  /// Gives a task a due date, a hard deadline or a target date, or with `nil` clears it.
  public func setDue(_ taskID: TaskID, to date: CalendarDate?, isHard: Bool) {
    perform { (log) throws(CommandError) in
      try commands.setDue(taskID: taskID, to: date, isHard: isHard, log: log)
    }
  }

  /// Gives a task's due date a time of day, in minutes after midnight, or with `nil` removes it.
  public func setDueTime(_ taskID: TaskID, to minute: Int?) {
    perform { (log) throws(CommandError) in
      try commands.setDueTime(taskID: taskID, to: minute, log: log)
    }
  }

  /// The minute after midnight a task planned for a day starts at; `nil` if it has none, or is planned for none.
  public func plannedStart(of taskID: TaskID) -> Int? {
    observing { state in state.scheduledDate(of: taskID).flatMap { state.startMinute(of: taskID, on: $0) } }
  }

  /// Gives a task planned for a day a start time on it, or with `nil` removes it. A task planned for no day is left.
  public func setPlannedStart(_ taskID: TaskID, to minute: Int?) {
    guard let day = state.scheduledDate(of: taskID) else { return }
    perform { (log) throws(CommandError) in
      try commands.setStart(taskID: taskID, on: day, minute: minute, log: log)
    }
  }

  /// When a task is due; `nil` if it has no due date.
  public func dueDate(of taskID: TaskID) -> DueDate? {
    observing { $0.dueDate(of: taskID) }
  }

  /// Holds a task back until a day: it is no candidate for Today's plan before then.
  public func setDeferUntil(_ taskID: TaskID, to date: CalendarDate) {
    perform { (log) throws(CommandError) in
      try commands.setDeferUntil(taskID: taskID, to: date, log: log)
    }
  }

  /// Clears a task's start date.
  public func clearDeferUntil(_ taskID: TaskID) {
    perform { (log) throws(CommandError) in
      try commands.setDeferUntil(taskID: taskID, to: nil, log: log)
    }
  }

  /// The day a task is held back until; `nil` if it has no start date.
  public func deferUntil(of taskID: TaskID) -> CalendarDate? {
    observing { $0.deferUntil(of: taskID) }
  }

  /// Fills the calendar's days and the tasks of the day picked.
  func presentCalendar() {
    let first = today.adding(days: -Self.calendarDaysBefore)
    let count = Self.calendarDaysBefore + Self.calendarDaysAfter + 1
    calendarDays = state.calendar(for: currentContext, from: first, days: count)
    calendarEntries = calendarDate.map { state.calendarEntries(for: currentContext, on: $0, today: today) } ?? []
  }
}
