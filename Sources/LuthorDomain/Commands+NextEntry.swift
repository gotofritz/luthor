// The next occurrence of a repeating task is an entry: not ticked, dated, with no block. The due date is the date of
// the earliest entry not ticked, so it is written with the entry and never read back from it (no event of its own).
extension LibraryState {
  /// The entry that stands for the next occurrence of `taskID`: the first one not ticked that has a date and no block.
  /// A repeating task whose recurring date was taken off (see `Commands.clearRecurringDate`) has its dash entry with
  /// no date instead.
  public func nextEntry(of taskID: TaskID) -> TaskEntry? {
    let attached = Set(blocks(of: taskID).compactMap(\.block.entryID))
    let open = entries(of: taskID).filter { $0.isDone != true && !attached.contains($0.id) }
    if let dated = open.first(where: { $0.date != nil }) { return dated }
    guard repeatRule(of: taskID) != nil else { return nil }
    return open.first { $0.text == Commands.newStepText }
  }
}

extension Commands {
  /// The event that makes an entry for an occurrence of `taskID` on `date`: a dash, not ticked, with no block.
  func newNextEntry(of taskID: TaskID, on date: CalendarDate, log: [EventEnvelope]) -> EventEnvelope {
    let entry = EntrySet(
      entryID: EntryID(ids.next()), taskID: taskID, text: Self.newStepText, isDone: false, date: date)
    return envelope(EventID(ids.next()), .entrySet(entry), log: log)
  }

  /// The event that gives the entry `held` of `taskID` this day and start, keeping its text and tick.
  func movedEntry(
    _ held: TaskEntry, of taskID: TaskID, to date: CalendarDate?, start: Int?, log: [EventEnvelope]
  ) -> EventEnvelope {
    let set = EntrySet(
      entryID: held.id, taskID: taskID, text: held.text, isDone: held.isDone, date: date, start: start,
      minutes: held.minutes)
    return envelope(EventID(ids.next()), .entrySet(set), log: log)
  }

  /// The events that make the due date of the repeating task `taskID` the date of its earliest entry not ticked, keeping
  /// whether it is hard and its time of day. None for a task that does not repeat, has no such entry or is already so.
  func syncDue(of taskID: TaskID, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID), state.repeatRule(of: taskID) != nil,
      let target = state.entries(of: taskID).filter({ $0.isDone != true }).compactMap(\.date).min()
    else { return [] }
    let due = state.dueDate(of: taskID)
    guard due?.date != target else { return [] }
    let set = TaskDueSet(taskID: taskID, date: target, isHard: due?.isHard ?? false, minute: due?.minute)
    return [envelope(EventID(ids.next()), .taskDueSet(set), log: log)]
  }

  /// The events that plan the repeating task `taskID` for the date of its next entry, leaving its blocks where they
  /// are. None for a task that does not repeat, has no dated next entry, is a someday task or is planned for that day
  /// already.
  func planForNextEntry(of taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isMultiple(taskID), state.repeatRule(of: taskID) != nil, let next = state.nextEntry(of: taskID)?.date,
      state.openTasks.first(where: { $0.id == taskID })?.priority != .someday
    else { return [] }
    return try plan(taskID: taskID, on: next, leavingBlocks: true, log: log)
  }

  /// The events that take the recurring date off the repeating task `taskID`: its next entry keeps no date and its due
  /// date goes, and the rule stays, so the task is a candidate by its rule again. None for a task that does not repeat.
  func clearRecurringDate(of taskID: TaskID, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isMultiple(taskID), state.repeatRule(of: taskID) != nil else { return [] }
    var events: [EventEnvelope] = []
    if let pending = state.nextEntry(of: taskID), pending.date != nil {
      events.append(movedEntry(pending, of: taskID, to: nil, start: nil, log: log))
    }
    if state.dueDate(of: taskID) != nil {
      let cleared = TaskDueSet(taskID: taskID, date: nil, isHard: false)
      events.append(envelope(EventID(ids.next()), .taskDueSet(cleared), log: log + events))
    }
    return events
  }

  /// What follows an occurrence of the repeating task `taskID` that was done on `day`: the next entry, dated by the rule
  /// counted from the day, unless one waits already (an occurrence ticked while the next one has a block of its own), and
  /// the due date following. Nothing for a task that does not repeat.
  func advanceOccurrence(of taskID: TaskID, doneOn day: CalendarDate?, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID), let rule = state.repeatRule(of: taskID) else { return [] }
    var events: [EventEnvelope] = []
    if state.nextEntry(of: taskID) == nil, let doneOn = day ?? state.dueDate(of: taskID)?.date {
      let next = rule.nextDue(after: state.dueDate(of: taskID)?.date ?? doneOn, completedOn: doneOn, today: doneOn)
      events.append(newNextEntry(of: taskID, on: next, log: log))
    }
    return events + syncDue(of: taskID, log: log + events)
  }

  /// What follows an occurrence of the repeating task `taskID` that was skipped on `day`: the next entry takes the date the
  /// rule gives, counted as if it had been done that day.
  func skipOccurrence(of taskID: TaskID, on day: CalendarDate?, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID), let rule = state.repeatRule(of: taskID),
      let doneOn = day ?? state.dueDate(of: taskID)?.date
    else { return [] }
    let next = rule.nextDue(after: state.dueDate(of: taskID)?.date ?? doneOn, completedOn: doneOn, today: doneOn)
    var events: [EventEnvelope] = []
    if let pending = state.nextEntry(of: taskID) {
      events.append(movedEntry(pending, of: taskID, to: next, start: nil, log: log))
    } else {
      events.append(newNextEntry(of: taskID, on: next, log: log))
    }
    return events + syncDue(of: taskID, log: log + events)
  }
}
