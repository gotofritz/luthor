// A task planned for a day is also an entry: an unticked entry with that date and no block. In its own file
// (SwiftLint file_length) rather than suppressed.
extension Commands {
  /// The events that put the open task `taskID` on the day `planned`, or on no day, writing entries: a task is on the days
  /// of its entries (and blocks) that are not ticked, so planning is dating one. `old` is the day it was on before
  /// (`nil` when it had none).
  ///
  /// On a day, the entry that carries it is an unticked entry with no block: the one dated `old`, else the first with
  /// no date, which is given the day; with none, a dash is made dated that day, unless an open block already stands for
  /// the plan on the day. On no day, the dash that carried `old` goes, and any other entry that did loses its date (the
  /// next entry of a repeating task keeps its place, with no date). A project and a task that is not open are left alone.
  func putOnDay(of taskID: TaskID, to planned: CalendarDate?, from old: CalendarDate?, log: [EventEnvelope])
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID), task.kind == nil else { return [] }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    let free = state.entries(of: taskID).filter { $0.isDone == false && !attached.contains($0.id) }
    guard let planned else {
      guard let old, let carrier = free.first(where: { $0.date == old }) else { return [] }
      if isPlainDash(carrier), !state.isRepeatingTask(taskID) { return [removedEntry(carrier, of: taskID, log: log)] }
      return [movedEntry(carrier, of: taskID, to: nil, start: nil, log: log)]
    }
    if free.contains(where: { $0.date == planned }) {
      // Another entry carries the day (the date of one was chosen), so a dash that carried the old day is of no use.
      if let old, old != planned, let stale = free.first(where: { $0.date == old && isPlainDash($0) }) {
        return [removedEntry(stale, of: taskID, log: log)]
      }
      return []
    }
    if let carrier = free.first(where: { old != nil && $0.date == old }) ?? free.first(where: { $0.date == nil }) {
      return [movedEntry(carrier, of: taskID, to: planned, start: carrier.start, log: log)]
    }
    if state.blocks(of: taskID, on: planned).contains(where: { !$0.isDone }) { return [] }
    return [newNextEntry(of: taskID, on: planned, log: log)]
  }

  /// Whether the entry is only a dash made for a plan: no other text, no start and no minutes.
  private func isPlainDash(_ entry: TaskEntry) -> Bool {
    entry.text == Self.newStepText && entry.start == nil && entry.minutes == nil
  }

  private func removedEntry(_ entry: TaskEntry, of taskID: TaskID, log: [EventEnvelope]) -> EventEnvelope {
    envelope(EventID(ids.next()), .entryRemoved(EntryRemoved(taskID: taskID, entryID: entry.id)), log: log)
  }

  /// Plans the open task `taskID` for `date`, the date of the entry `entryID` that is not ticked and has no block, and
  /// puts a block for that entry on the day at `hours`: the entry is given that date if it has another, and the
  /// block, which is the entry's whichever entries come before it, takes the entry's start. A ticked entry and an entry
  /// that has a block write nothing: they are history, or placed on the grid already. A someday task is promoted to no
  /// priority first.
  public func scheduleFromEntry(
    taskID: TaskID, entryID: EntryID, on date: CalendarDate, hours: DayHours, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard let held = task.entries.first(where: { $0.id == entryID }) else { throw .noEntry(entryID) }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    guard held.isDone == false, !attached.contains(entryID) else { return [] }
    guard hours.isValid else { throw .invalidHours }
    var events = try promoted(task, log: log)
    if state.delegation(of: taskID) != nil {
      events.append(envelope(EventID(ids.next()), .taskReclaimed(TaskReclaimed(taskID: taskID)), log: log + events))
    }
    if held.date != date {
      events.append(movedEntry(held, of: taskID, to: date, start: held.start, log: log))
    }
    return try events
      + addBlock(
        forTask: taskID, on: date, start: hours.start, end: hours.end, forEntry: entryID, log: log + events)
  }
}
