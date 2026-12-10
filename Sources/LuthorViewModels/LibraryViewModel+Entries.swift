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

  /// Adds an entry to the end of a task's list. In steps mode a new entry is a step to tick, so it starts unticked
  /// unless `isDone` says otherwise. Blank text changes nothing.
  public func addEntry(
    to taskID: TaskID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil, minutes: Int? = nil
  ) {
    let tick = isDone ?? (mode(of: taskID) == .steps ? false : nil)
    perform { (log) throws(CommandError) in
      try commands.addEntry(taskID: taskID, text: text, isDone: tick, date: date, minutes: minutes, log: log)
    }
  }

  /// Changes an entry's text and, where it has them, keeps its tick, day and minutes.
  public func updateEntry(_ entryID: EntryID, of taskID: TaskID, text: String) {
    guard let held = entries(of: taskID).first(where: { $0.id == entryID }) else { return }
    update(TaskEntry(id: entryID, text: text, isDone: held.isDone, date: held.date, minutes: held.minutes), of: taskID)
  }

  /// Gives the entry with the ID of `entry` this text, tick, day and minutes, all of them: what is left out is
  /// cleared.
  public func update(_ entry: TaskEntry, of taskID: TaskID) {
    perform { (log) throws(CommandError) in try commands.updateEntry(taskID: taskID, to: entry, log: log) }
  }

  /// Ticks an entry, or with `false` unticks it. The task stays open.
  public func setEntry(_ entryID: EntryID, of taskID: TaskID, done: Bool) {
    perform { (log) throws(CommandError) in
      try commands.setEntry(taskID: taskID, entryID: entryID, done: done, log: log)
    }
  }

  /// Takes an entry off a task's list.
  public func removeEntry(_ entryID: EntryID, of taskID: TaskID) {
    perform { (log) throws(CommandError) in
      try commands.removeEntry(taskID: taskID, entryID: entryID, log: log)
    }
  }
}
