import LuthorDomain

// A task's list of entries, edited on its card. Each change is one step to undo.
extension LibraryViewModel {
  /// The task's list, in order.
  public func entries(of taskID: TaskID) -> [TaskEntry] {
    observing { $0.entries(of: taskID) }
  }

  /// Adds an entry to the end of a task's list. A new entry is one to tick, so it starts unticked unless `isDone`
  /// says otherwise. Blank text changes nothing.
  public func addEntry(
    to taskID: TaskID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil, start: Int? = nil,
    minutes: Int? = nil
  ) {
    let tick = isDone ?? false
    perform { (log) throws(CommandError) in
      try commands.addEntry(
        taskID: taskID, text: text, isDone: tick, date: date, start: start, minutes: minutes, log: log)
    }
  }

  /// Plans the task for the date of one of its entries, giving the entry the date if it has another, and puts a block
  /// for that entry on the day, in the first gap (from now on today, else from the day start) as long as the task's
  /// estimate: what clicking a date (or choosing a day from the calendar icon) of an entry that is not ticked and has
  /// no block does. Then Today is shown on that day with the task selected. One step to undo; nothing is written when the day has no room or the task cannot be planned (a someday task), and the window says why.
  public func scheduleFromEntry(_ entryID: EntryID, of taskID: TaskID, on date: CalendarDate) {
    guard let task = state.context(currentContext).openTasks.first(where: { $0.id == taskID }) else { return }
    guard let start = firstGap(estimate: task.estimate, on: date, leaving: taskID) else {
      errorMessage = "There is no room for a block on \(date.isoString)."
      return
    }
    let length = task.estimate ?? settings(of: currentContext).defaultEstimateMinutes
    perform(reportsFailure: true) { (log) throws(CommandError) in
      try commands.scheduleFromEntry(
        taskID: taskID, entryID: entryID, on: date, hours: DayHours(start: start, end: start + length), log: log)
    }
    if let made = state.blocks(of: taskID).first(where: { $0.block.entryID == entryID && $0.date == date }) {
      reveal(minute: (made.block.start + made.block.end) / 2, on: date, of: taskID)
    }
  }

  /// Whether the entry has a block that its day and times can show: ticked or not.
  public func canShowBlock(of entry: TaskEntry, in taskID: TaskID) -> Bool {
    observing { state in state.blocks(of: taskID).contains { $0.block.entryID == entry.id } }
  }

  /// Shows the day of the block of an entry on the Today view, with the task selected, and asks the hour grid to bring
  /// the middle of the block to its middle. Writes nothing, and does nothing for an entry with no block.
  public func showBlock(of entryID: EntryID, in taskID: TaskID) {
    guard let linked = state.blocks(of: taskID).first(where: { $0.block.entryID == entryID }) else { return }
    reveal(minute: (linked.block.start + linked.block.end) / 2, on: linked.date, of: taskID)
  }

  /// Shows the Today view (from whichever view the window is on) on `day` with the task selected, so its block is the
  /// selected one, and asks the hour grid to bring `minute` to its middle.
  private func reveal(minute: Int, on day: CalendarDate, of taskID: TaskID) {
    if section != .today { show(.today) }
    selection = taskID
    if planDate != day { showDay(day) }
    dayModel.revealCount += 1
    gridReveal = GridReveal(minute: minute, token: dayModel.revealCount)
  }

  /// Whether the task is offered Log Done: an open task with no repeat rule (one with a rule is ticked instead).
  public func canLogDone(_ taskID: TaskID) -> Bool {
    observing { $0.context(currentContext).openTasks.contains { $0.id == taskID } && !$0.isRepeatingTask(taskID) }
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

  /// Whether the card of the task offers Task Done: the task is open.
  public func canCompleteFromCard(_ taskID: TaskID) -> Bool {
    observing { $0.context(currentContext).openTasks.contains { $0.id == taskID } }
  }

  /// What the card's Task Done button does: what ticking the task in a list does.
  public func completeFromCard(_ taskID: TaskID) {
    complete(taskID)
  }

  /// Log Done: logs that the task was done today with an entry, and it stays open. For a standing job that has no
  /// repeat rule.
  public func logDone(_ taskID: TaskID) {
    let day = clock()
    let minute = minuteClock()
    pinPlace(of: taskID)
    perform { (log) throws(CommandError) in
      try commands.logDone(taskID: taskID, today: day, atMinute: minute, log: log)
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
