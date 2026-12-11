import LuthorDomain

// A task's mode and its list of entries, edited on its card. Each change is one step to undo.
extension LibraryViewModel {
  /// What the task is: standalone, in steps or a series.
  public func mode(of taskID: TaskID) -> TaskMode {
    observing { $0.mode(of: taskID) }
  }

  /// Gives a task a mode. Its entries stay as they are.
  public func setMode(_ taskID: TaskID, to mode: TaskMode) {
    perform { (log) throws(CommandError) in try commands.setMode(taskID: taskID, to: mode, log: log) }
  }

  /// The task's list, in order.
  public func entries(of taskID: TaskID) -> [TaskEntry] {
    observing { $0.entries(of: taskID) }
  }

  /// Adds an entry to the end of a task's list. In steps mode and in a series a new entry is one to tick (a step, or an
  /// occurrence a block can take), so it starts unticked unless `isDone` says otherwise. Blank text changes nothing.
  public func addEntry(
    to taskID: TaskID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil, start: Int? = nil,
    minutes: Int? = nil
  ) {
    let tick = isDone ?? (mode(of: taskID) == .standalone ? nil : false)
    perform { (log) throws(CommandError) in
      try commands.addEntry(
        taskID: taskID, text: text, isDone: tick, date: date, start: start, minutes: minutes, log: log)
    }
  }

  /// Changes an entry's text and, where it has them, keeps its tick, day, start and minutes.
  public func updateEntry(_ entryID: EntryID, of taskID: TaskID, text: String) {
    guard let held = entries(of: taskID).first(where: { $0.id == entryID }) else { return }
    update(
      TaskEntry(
        id: entryID, text: text, isDone: held.isDone, date: held.date, start: held.start, minutes: held.minutes),
      of: taskID)
  }

  /// Gives the entry with the ID of `entry` this text, tick, day, start and minutes, all of them: what is left out is
  /// cleared.
  public func update(_ entry: TaskEntry, of taskID: TaskID) {
    perform { (log) throws(CommandError) in try commands.updateEntry(taskID: taskID, to: entry, log: log) }
  }

  /// Ticks an entry, or with `false` unticks it. The task stays open. A ticked entry has the times of the task's
  /// block today, or else the time it was ticked and no duration; unticking clears them.
  public func setEntry(_ entryID: EntryID, of taskID: TaskID, done: Bool) {
    let day = clock()
    let minute = minuteClock()
    perform { (log) throws(CommandError) in
      try commands.setEntry(
        taskID: taskID, entryID: entryID, done: done, today: day, atMinute: minute, log: log)
    }
  }

  /// Takes an entry off a task's list.
  public func removeEntry(_ entryID: EntryID, of taskID: TaskID) {
    perform { (log) throws(CommandError) in
      try commands.removeEntry(taskID: taskID, entryID: entryID, log: log)
    }
  }
}

/// What an entry says before its text: its day, start and minutes, as `2024-03-22 14:33 30m`, each left out when
/// the entry has none; `nil` when it has none of them.
public func entryDetail(_ entry: TaskEntry) -> String? {
  let parts = [entry.date?.isoString, entry.start.map(clockText), entry.minutes.map(EstimateScale.label)]
    .compactMap { $0 }
  return parts.isEmpty ? nil : parts.joined(separator: " ")
}
