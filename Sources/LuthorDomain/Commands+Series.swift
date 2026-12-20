// A series is one standing task done many times: finishing an occurrence logs an entry, and the task stays open.
extension Commands {
  /// What a finished occurrence of a series is called on its history, until it is given another text.
  static let occurrenceText = "Done"

  /// Finishes this occurrence of the series `taskID` on `today`: an entry with the day, start and minutes of the
  /// task's block that day if it has one, else the time of day `atMinute` (no duration, or the `minutes` it took),
  /// and the task moves on (see `moveOn`), its blocks today ticked, so they stay on the calendar as done.
  func finishOccurrence(
    of taskID: TaskID, on today: CalendarDate?, times: EntryTimes, state: LibraryState, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let planned = today.flatMap { state.blocks(of: taskID, on: $0).first { !$0.isDone && $0.entryID != nil } }
    let held =
      state.entries(of: taskID).first { $0.id == planned?.entryID && $0.isDone == false } ?? state.nextEntry(of: taskID)
    let entry = EntrySet(
      entryID: held?.id ?? EntryID(ids.next()), taskID: taskID, text: held?.text ?? Self.occurrenceText, isDone: true,
      date: today, start: times.start, minutes: times.minutes)
    var events = [envelope(EventID(ids.next()), .entrySet(entry), log: log)]
    events += try moveOn(taskID, from: today, isDone: true, state: state, log: log + events)
    return events
  }

  /// The start and minutes of an occurrence of `taskID` done on `today`: its block's if it has one that day, else
  /// the time of day `atMinute` with the `minutes` it took, none if not given. Negative minutes are refused.
  func occurrenceTimes(
    of taskID: TaskID, on today: CalendarDate?, atMinute: Int?, minutes: Int?, in state: LibraryState
  ) throws(CommandError) -> EntryTimes {
    var times = tickTimes(of: taskID, on: today, atMinute: atMinute, in: state)
    if let given = try Self.entryMinutes(minutes), times.minutes == 0 || times.start == nil { times.minutes = given }
    return times
  }

  /// Moves the series `taskID` past this occurrence, done or skipped on `today`: a task with a rule is due by the
  /// rule as of `today` (counted from its due date, or from `today` if it has none, as the task made by a repeat
  /// was), keeping the kind and time of its due date, and is planned for the date of its next entry, whatever day it
  /// was planned for. When it was done, its first block today not ticked is ticked, so it stands on the calendar
  /// as done and the task's other blocks stay; when it was skipped, its blocks today are taken off. A task with no
  /// rule that is planned for `today` or an earlier day is planned for no day. With no `today` the occurrence counts
  /// as done on its due date.
  func moveOn(
    _ taskID: TaskID, from today: CalendarDate?, isDone: Bool, state: LibraryState, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    var events: [EventEnvelope] = []
    if let today {
      if isDone {
        if let own = state.blocks(of: taskID, on: today).first(where: { !$0.isDone }) {
          events += try tickBlockOnly(own.id, isDone: true, log: log + events)
        }
      } else {
        for block in state.blocks(of: taskID, on: today) {
          events += try removeBlock(block.id, log: log + events)
        }
      }
    }
    if state.repeatRule(of: taskID) != nil {
      events +=
        isDone
        ? advanceOccurrence(of: taskID, doneOn: today, log: log + events)
        : skipOccurrence(of: taskID, on: today, log: log + events)
      return try events + planForNextEntry(of: taskID, log: log + events)
    }
    guard let planned = state.scheduledDate(of: taskID), today.map({ planned <= $0 }) ?? true else { return events }
    if isDone {
      let unplanned = TaskUnscheduled(taskID: taskID)
      events.append(envelope(EventID(ids.next()), .taskUnscheduled(unplanned), log: log + events))
      return events
    }
    return try events + unschedule(taskID: taskID, log: log + events)
  }
}
