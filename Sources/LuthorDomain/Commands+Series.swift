// A series is one standing task done many times: finishing an occurrence logs an entry, and the task stays open.
extension Commands {
  /// What a finished occurrence of a series is called on its history, until it is given another text.
  static let occurrenceText = "Done"

  /// Finishes this occurrence of the series `taskID` on `today`: an entry with the day and the `minutes` it took,
  /// and the task moves on (see `moveOn`).
  func finishOccurrence(
    of taskID: TaskID, on today: CalendarDate?, minutes: Int?, state: LibraryState, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let entry = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: Self.occurrenceText, isDone: true, date: today,
      minutes: try Self.entryMinutes(minutes))
    var events = [envelope(EventID(ids.next()), .entrySet(entry), log: log)]
    events += try moveOn(taskID, from: today, state: state, log: log + events)
    return events
  }

  /// Moves the series `taskID` past this occurrence, done or skipped on `today`: a task with a rule is due by the
  /// rule as of `today` (counted from its due date, or from `today` if it has none, as the task made by a repeat
  /// was), keeping the kind and time of its due date, and a task planned for a day leaves it, with its blocks there,
  /// to be a candidate again. With no `today` the occurrence counts as done on its due date.
  func moveOn(_ taskID: TaskID, from today: CalendarDate?, state: LibraryState, log: [EventEnvelope])
    throws(CommandError) -> [EventEnvelope]
  {
    var events: [EventEnvelope] = []
    let due = state.dueDate(of: taskID)
    if let rule = state.repeatRule(of: taskID), let doneOn = today ?? due?.date {
      let next = rule.nextDue(after: due?.date ?? doneOn, completedOn: doneOn, today: doneOn)
      let set = TaskDueSet(taskID: taskID, date: next, isHard: due?.isHard ?? false, minute: due?.minute)
      events.append(envelope(EventID(ids.next()), .taskDueSet(set), log: log))
    }
    return try events + unschedule(taskID: taskID, log: log + events)
  }
}
