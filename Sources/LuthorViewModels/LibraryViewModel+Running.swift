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

  /// Stops a running task at the time now: a shortcut for completing it. Its block ends now, with the minutes of
  /// the run as its estimate and added to the time logged for it, and the task is done where it stood. For a task in
  /// steps mode only the step under way is done, as ticking its block says (so the other steps stay where they are);
  /// any other change of times goes through Edit Times.
  /// Later tasks move along if the block now overlaps them. One step to undo.
  public func stopNow(_ taskID: TaskID) {
    guard let start = runningStart(of: taskID) else { return }
    let day = planDate
    let elapsed = min(max(1, minuteOfDay - start), dayLimit - start)
    groupingUndo {
      setTimes(taskID, start: start, end: start + elapsed)
      perform { (log) throws(CommandError) in
        let logged = state.loggedMinutes(of: taskID, on: day) ?? 0
        return try commands.logTime(taskID: taskID, on: day, minutes: logged + elapsed, log: log)
      }
      if mode(of: taskID) == .multiple, let running = state.blocks(of: taskID, on: day).first(where: { !$0.isDone }) {
        tickBlock(running.id)
      } else {
        complete(taskID)
      }
    }
  }

  /// Gives a planned task's own block a start and an end, and the tasks and blocks around it make room. For a
  /// standalone task the minutes between them are its estimate; for a step or an occurrence of a series the estimate
  /// stays the ideal length and the block is marked as sized by hand. Nothing happens unless the end is after the
  /// start.
  public func setTimes(_ taskID: TaskID, start: Int, end: Int) {
    guard end > start else { return }
    let standalone = mode(of: taskID) == .standalone
    groupingUndo {
      if standalone { estimate(taskID, as: end - start) }
      let day = planDate
      if state.blocks(of: taskID, on: day).first(where: { !$0.isDone }) == nil {
        place(taskID, atMinute: start)
        if standalone { return }
      }
      if let held = state.blocks(of: taskID, on: day).first(where: { !$0.isDone }) {
        setBlockTimes(held.id, start: start, end: end, on: day)
      }
    }
  }

  /// Gives a block the start and end of `start` and `end`; the tasks and blocks around it make room. Nothing happens
  /// unless the end is after the start. The task's estimate stays as it is.
  public func setBlockTimes(_ blockID: BlockID, start: Int, end: Int) {
    setBlockTimes(blockID, start: start, end: end, on: planDate)
  }

  private func setBlockTimes(_ blockID: BlockID, start: Int, end: Int, on day: CalendarDate) {
    guard end > start, let held = state.block(blockID)?.block else { return }
    updateBlock(blockID, title: held.title, start: start, end: end)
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
