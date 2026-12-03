import LuthorDomain

// Starting and stopping a task now, on today's plan: the clock for the time a task took. In its own file
// (SwiftLint file_length) rather than suppressed.
extension LibraryViewModel {
  /// Whether the task is under way: planned for today with a start of its own that is not in the future.
  public func isRunning(_ taskID: TaskID) -> Bool {
    runningStart(of: taskID) != nil
  }

  /// The start of a task that is under way, as minutes after midnight.
  private func runningStart(of taskID: TaskID) -> Int? {
    guard planDate == today else { return nil }
    return plan.entries.first { $0.task.id == taskID }?.start.flatMap { $0 <= minuteOfDay ? $0 : nil }
  }

  /// Starts the task at the time now: the same as giving it that start time. It does nothing unless the day
  /// shown is today.
  public func startNow(_ taskID: TaskID) {
    guard planDate == today else { return }
    place(taskID, atMinute: minuteOfDay)
  }

  /// Stops a running task at the time now: the run, from its start to now, becomes a step of its own, a copy of
  /// the task as long as the run, done and left at its real time, with the minutes logged on it. The task keeps
  /// what is left of its estimate (all of it if the run used it up) and follows the other tasks. Later tasks
  /// move along if the step overlaps them. Undo takes it all back; Redo does not bring it back.
  public func stopNow(_ taskID: TaskID) {
    guard let start = runningStart(of: taskID) else { return }
    let day = planDate
    let elapsed = min(max(1, minuteOfDay - start), dayLimit - start)
    let estimate = plan.entries.first { $0.task.id == taskID }?.minutes ?? 0
    groupingUndo(redoable: false) {
      place(taskID, atMinute: nil)
      if estimate > elapsed {
        self.estimate(taskID, as: estimate - elapsed)
      }
      guard let step = copyAsStep(of: taskID, minutes: elapsed) else { return }
      schedule(step, on: day)
      setTimes(step, start: start, end: start + elapsed)
      perform { (log) throws(CommandError) in
        try commands.logTime(taskID: step, on: day, minutes: elapsed, log: log)
      }
      complete(step)
    }
  }

  /// Gives a planned task's own block a start and an end: the minutes between them, and those of its sessions,
  /// are its estimate, and the tasks and blocks around it make room. Nothing happens unless the end is after
  /// the start.
  public func setTimes(_ taskID: TaskID, start: Int, end: Int) {
    guard end > start else { return }
    let inSessions = plan.sessions.filter { $0.task.id == taskID }.reduce(0) { $0 + $1.minutes }
    groupingUndo {
      estimate(taskID, as: end - start + inSessions)
      place(taskID, atMinute: start)
    }
  }

  /// Gives a planned task that follows the others the start it has now, so it keeps its place on the calendar
  /// once it is done.
  func pinPlace(of taskID: TaskID) {
    guard plan.entries.first(where: { $0.task.id == taskID })?.start == nil,
      let slot = planSlots.first(where: { $0.entry.task.id == taskID })
    else { return }
    place(taskID, atMinute: slot.start)
  }
}
