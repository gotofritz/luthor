// Finishing an occurrence of a task with a repeat rule, and Log Done for a standing job with none: an entry is
// logged and the task stays open.
extension Commands {
  /// Log Done: logs that the open task `taskID` was done on `today` with an entry, as finishing an occurrence of a
  /// task with a repeat rule does, and the task stays open. A task with no rule that was planned for `today` or an
  /// earlier day is planned for no day. A project is refused.
  public func logDone(
    taskID: TaskID, today: CalendarDate? = nil, atMinute: Int? = nil, minutes: Int? = nil, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID), task.kind == nil else { throw .noOpenTask(taskID.rawValue) }
    let times = try occurrenceTimes(of: taskID, on: today, atMinute: atMinute, minutes: minutes, in: state)
    return try finishOccurrence(of: taskID, on: today, times: times, state: state, log: log)
  }

  /// What a finished occurrence of a series is called on its history, until it is given another text.
  static let occurrenceText = "Done"

  /// Finishes this occurrence of the series `taskID` on `today`: an entry with the day, start and minutes of the
  /// task's block that day if it has one, else the time of day `atMinute` (no duration, or the `minutes` it took),
  /// and the task moves on (see `moveOn`), its blocks today ticked, so they stay on the calendar as done.
  func finishOccurrence(
    of taskID: TaskID, on today: CalendarDate?, times: EntryTimes, state: LibraryState, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let own = today.flatMap { state.blocks(of: taskID, on: $0).first { !$0.isDone } }
    let planned = own.flatMap { $0.entryID != nil ? $0 : nil }
    let held =
      state.entries(of: taskID).first { $0.id == planned?.entryID && $0.isDone == false } ?? state.nextEntry(of: taskID)
    let entry = EntrySet(
      entryID: held?.id ?? EntryID(ids.next()), taskID: taskID,
      text: Self.occurrenceText(of: held, in: state, task: taskID),
      isDone: true,
      date: today, start: times.start, minutes: times.minutes)
    var events = [envelope(EventID(ids.next()), .entrySet(entry), log: log)]
    // The block that stands for the occurrence is for its entry, so ticking it does not make another.
    if let own, own.entryID == nil, let place = state.block(own.id) {
      let linked = BlockSet(
        blockID: own.id, contextID: place.contextID, date: place.date, start: own.start, end: own.end,
        taskID: taskID, title: nil, entryID: entry.entryID, sizedByHand: own.isSizedByHand ? true : nil)
      events.append(envelope(EventID(ids.next()), .blockSet(linked), log: log + events))
    }
    events += try moveOn(taskID, from: today, isDone: true, state: state, log: log + events)
    return events
  }

  /// What the entry of an occurrence is called: the text the entry has, except that a dash made for the plan or a block
  /// of a task with no repeat rule is "Done".
  private static func occurrenceText(of held: TaskEntry?, in state: LibraryState, task taskID: TaskID) -> String {
    guard let held else { return occurrenceText }
    return held.text == newStepText && state.repeatRule(of: taskID) == nil ? occurrenceText : held.text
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
    // The occurrence finished is the earliest one still to do, with a block or not.
    let occurrence = state.entries(of: taskID).filter { $0.isDone != true }.compactMap(\.date).min()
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
        ? advanceOccurrence(of: taskID, doneOn: today, occurrence: occurrence, log: log + events)
        : skipOccurrence(of: taskID, on: today, occurrence: occurrence, log: log + events)
      return try events + planForNextEntry(of: taskID, log: log + events)
    }
    guard let planned = state.scheduledDate(of: taskID), today.map({ planned <= $0 }) ?? true else { return events }
    if isDone { return events + putOnDay(of: taskID, to: nil, from: planned, log: log + events) }
    return try events + unschedule(taskID: taskID, log: log + events)
  }
}
