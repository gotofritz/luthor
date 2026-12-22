// The next occurrence of a repeating task is an entry: not ticked, dated, with no block. Its Deadline is its own and
// does not follow the entries.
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

  /// The events that plan the repeating task `taskID` for the date of its next entry, leaving its blocks where they
  /// are. None for a task that does not repeat, has no dated next entry, is a someday task or is planned for that day
  /// already.
  func planForNextEntry(of taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isRepeatingTask(taskID), let next = state.nextEntry(of: taskID)?.date,
      state.openTasks.first(where: { $0.id == taskID })?.priority != .someday
    else { return [] }
    return try plan(taskID: taskID, on: next, leavingBlocks: true, log: log)
  }

  /// The events that take the recurring date off the repeating task `taskID`: its next entry keeps no date, and the rule
  /// stays, so the task is a candidate by its rule again. None for a task that does not repeat.
  func clearRecurringDate(of taskID: TaskID, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isRepeatingTask(taskID) else { return [] }
    var events: [EventEnvelope] = []
    if let pending = state.nextEntry(of: taskID), pending.date != nil {
      events.append(movedEntry(pending, of: taskID, to: nil, start: nil, log: log))
    }
    return events
  }

  /// What follows an occurrence of the repeating task `taskID` that was done on `day`: the next entry, dated by the rule
  /// counted from the day the occurrence was planned for (`occurrence`, else `day`), unless one waits already (an
  /// occurrence ticked while the next one has a block of its own). Nothing for a task that does not repeat.
  func advanceOccurrence(
    of taskID: TaskID, doneOn day: CalendarDate?, occurrence: CalendarDate? = nil, log: [EventEnvelope]
  ) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID), let rule = state.repeatRule(of: taskID) else { return [] }
    guard state.nextEntry(of: taskID) == nil, let doneOn = day ?? occurrence else { return [] }
    let next = rule.nextDue(after: occurrence ?? doneOn, completedOn: doneOn, today: doneOn)
    return [newNextEntry(of: taskID, on: next, log: log)]
  }

  /// What follows an occurrence of the repeating task `taskID` that was skipped on `day`: the next entry takes the date the
  /// rule gives, counted as if it had been done that day.
  func skipOccurrence(
    of taskID: TaskID, on day: CalendarDate?, occurrence: CalendarDate? = nil, log: [EventEnvelope]
  ) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID), let rule = state.repeatRule(of: taskID), let doneOn = day ?? occurrence else {
      return []
    }
    let next = rule.nextDue(after: occurrence ?? doneOn, completedOn: doneOn, today: doneOn)
    if let pending = state.nextEntry(of: taskID) {
      return [movedEntry(pending, of: taskID, to: next, start: nil, log: log)]
    }
    return [newNextEntry(of: taskID, on: next, log: log)]
  }
}
