// A task planned for a day is also an entry: an unticked entry with that date and no block. In its own file
// (SwiftLint file_length) rather than suppressed.
extension Commands {
  /// The events that keep the entry of the open task `taskID` in step with the day it is planned for, run after a
  /// command changed that day from `old` (`nil` when it had none).
  ///
  /// Planned for a day, an unticked entry with no block that carries it is the one dated `old`, else the first with no
  /// date, which is given the day; with none, a dash is made dated that day, unless an open block already stands for
  /// the plan on the day. Planned for no day, a dash that carried `old` goes, and any other entry that did loses its date.
  /// A project, a task with a repeat rule (whose next entry is its plan) and a task that is not open are left alone.
  func syncPlanEntry(of taskID: TaskID, from old: CalendarDate?, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID), task.kind == nil, !state.isRepeatingTask(taskID) else { return [] }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    let free = state.entries(of: taskID).filter { $0.isDone == false && !attached.contains($0.id) }
    guard let planned = state.scheduledDate(of: taskID) else {
      guard let old, let carrier = free.first(where: { $0.date == old }) else { return [] }
      if isPlainDash(carrier) { return [removedEntry(carrier, of: taskID, log: log)] }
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
  /// puts a block for that entry on the day at `hours`: the entry is given that date if it has another, the task is
  /// planned for it with its open blocks taken along (it stays as it is when planned for the day already), and the
  /// block, which is the entry's whichever entries come before it, takes the entry's start. A ticked entry and an entry
  /// that has a block write nothing: they are history, or placed on the grid already.
  public func scheduleFromEntry(
    taskID: TaskID, entryID: EntryID, on date: CalendarDate, hours: DayHours, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard let held = task.entries.first(where: { $0.id == entryID }) else { throw .noEntry(entryID) }
    let attached = Set(state.blocks(of: taskID).compactMap(\.block.entryID))
    guard held.isDone == false, !attached.contains(entryID) else { return [] }
    guard hours.isValid else { throw .invalidHours }
    var events: [EventEnvelope] = []
    if held.date != date {
      events.append(movedEntry(held, of: taskID, to: date, start: held.start, log: log))
    }
    events += try moveToDay(taskID: taskID, to: date, log: log + events)
    return try events
      + addBlock(
        forTask: taskID, on: date, start: hours.start, end: hours.end, forEntry: entryID, log: log + events)
  }

  /// One-off, for a log written before the plan was an entry: the events that give every open task planned for a day
  /// an entry that carries it (`syncPlanEntry`), none for a task that has one. Writes nothing when run again.
  public func addPlanEntries(log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    var events: [EventEnvelope] = []
    for context in state.contexts {
      for task in state.openItems(in: context.id) where state.scheduledDate(of: task.id) != nil {
        events += syncPlanEntry(of: task.id, from: nil, log: log + events)
      }
    }
    return events
  }
}
