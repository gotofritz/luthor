import LuthorDomain

// Splitting a planned task in two on the day shown. In its own file (SwiftLint file_length) rather than
// suppressed.
extension LibraryViewModel {
  /// The task `taskID` was split off from; `nil` if it is no step.
  public func splitOrigin(of taskID: TaskID) -> TaskID? {
    state.splitOrigin(of: taskID)
  }

  /// All the steps of the piece of work `taskID` belongs to, the first task included, in the order they were
  /// captured. For setting the estimate against the time spent.
  public func steps(of taskID: TaskID) -> [TaskID] {
    state.steps(of: taskID)
  }

  /// The form that sets the times of a planned task, and can split it: the task's start and end, with Keep Original
  /// Duration as it was last left. `nil` if the task is not on the calendar.
  public func timesForm(ofTask taskID: TaskID) -> TimesForm? {
    guard let slot = planSlots.first(where: { $0.entry.task.id == taskID }) else { return nil }
    return TimesForm(
      start: slot.start, end: slot.end, keepsDuration: respectsEstimate, now: planDate == today ? minuteOfDay : nil,
      limit: dayLimit)
  }

  /// The form that sets the times of a block on the day shown, and can split its task: the block's start and end.
  /// `nil` if the block is not on the calendar.
  public func timesForm(ofBlock blockID: BlockID) -> TimesForm? {
    let span =
      planSlots.first(where: { $0.blockID == blockID }).map { ($0.start, $0.end) }
      ?? planBlocks.first(where: { $0.id == blockID }).map { ($0.start, $0.end) }
    guard let span else { return nil }
    return TimesForm(
      start: span.0, end: span.1, keepsDuration: respectsEstimate, now: planDate == today ? minuteOfDay : nil,
      limit: dayLimit)
  }

  /// Applies a form to a block: its times, which leave the task's estimate alone. A block of a task can be split
  /// like the task: the part kept is this block, and the new step is a task of its own.
  public func applyTimes(_ form: TimesForm, toBlock blockID: BlockID) {
    guard let held = state.block(blockID)?.block else { return }
    if form.splits, let taskID = held.taskID {
      splitTask(taskID, times: form.times, deferring: form.deferred, keeping: blockID)
    } else {
      setBlockTimes(blockID, start: form.time(.aStart), end: form.time(.aEnd))
    }
  }

  /// Applies a form to the task: its times, or with a split the split of `splitTask`.
  public func applyTimes(_ form: TimesForm, toTask taskID: TaskID) {
    if form.splits {
      splitTask(taskID, times: form.times, deferring: form.deferred)
    } else {
      setTimes(taskID, start: form.time(.aStart), end: form.time(.aEnd))
    }
  }

  /// Remembers whether Respect the estimate is ticked, for the next times form (and, through
  /// `onRespectsEstimateChanged`, the next start of the app). It is only a way of editing and writes nothing to the log.
  public func setRespectsEstimate(_ respects: Bool) {
    guard respects != respectsEstimate else { return }
    respectsEstimate = respects
    onRespectsEstimateChanged?(respects)
  }

  /// Splits a planned task into two steps that share nothing but the title: A keeps the task, with the times of
  /// `times`, and B is a new task, a copy of this one, that does not repeat and has the length of B. B is put on
  /// the day at its times, so setting the times of either leaves the other alone. With `deferring` B is not put on
  /// the day: it goes back among the candidates. Nothing happens unless A ends after it starts, and B too unless
  /// it is deferred.
  public func splitTask(_ taskID: TaskID, times: SplitTimes, deferring: Bool, keeping blockID: BlockID? = nil) {
    guard times.aEnd > times.aStart, deferring || times.bEnd > times.bStart else { return }
    // The copy a split makes is deleted by Undo, and a deleted copy cannot come back, so a split is not redone.
    groupingUndo(redoable: false) {
      let planned = planDate
      guard let step = copyAsStep(of: taskID, minutes: times.bEnd > times.bStart ? times.bEnd - times.bStart : 30)
      else { return }
      if !deferring {
        schedule(step, on: planned)
      }
      if let blockID {
        setBlockTimes(blockID, start: times.aStart, end: times.aEnd)
      } else {
        setTimes(taskID, start: times.aStart, end: times.aEnd)
      }
      if !deferring {
        setTimes(step, start: times.bStart, end: times.bEnd)
      }
    }
  }

  /// Makes a step of a task: a copy of the length `minutes` that shares nothing with it but the title, and does
  /// not repeat. Returns it, or `nil` if the task could not be copied. Meant to run inside `groupingUndo`.
  func copyAsStep(of taskID: TaskID, minutes: Int) -> TaskID? {
    let day = clock()
    let events = perform { (log) throws(CommandError) in
      try commands.duplicate(taskID: taskID, today: day, log: log)
    }
    for case .taskDuplicated(let duplicated) in events.map(\.payload) {
      // A copy cannot be taken back as an event of its own, so undoing it deletes it.
      undoGroup?.append(
        UndoStep(
          forward: [.taskDuplicated(duplicated)], backward: [.taskDeleted(TaskDeleted(taskID: duplicated.copy))]))
      estimate(duplicated.copy, as: minutes)
      // The copy is the rest of this occurrence, not a new series.
      stopRepeating(duplicated.copy)
      // The only thing the step keeps of the task: where it came from, to set the estimate against the time spent.
      perform { (log) throws(CommandError) in
        try commands.splitOff(taskID: duplicated.copy, from: taskID, log: log)
      }
      return duplicated.copy
    }
    return nil
  }
}
