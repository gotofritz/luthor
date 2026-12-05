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

  /// The split a task starts with, see `SplitEditor.proposal`, with Respect the estimate as it was last left;
  /// `nil` if the task is not on the calendar.
  public func splitEditor(of taskID: TaskID) -> SplitEditor? {
    guard let slot = planSlots.first(where: { $0.entry.task.id == taskID }) else { return nil }
    var editor = SplitEditor.proposal(
      start: slot.start, end: slot.end, estimate: slot.end - slot.start, now: planDate == today ? minuteOfDay : nil,
      limit: dayLimit)
    if !respectsEstimate { editor.setRespectsEstimate(false) }
    return editor
  }

  /// Remembers whether Respect the estimate is ticked, for the next Set Times or Split dialog (and, through
  /// `onRespectsEstimateChanged`, the next start of the app). It is only a way of editing and writes nothing to the log.
  public func setRespectsEstimate(_ respects: Bool) {
    guard respects != respectsEstimate else { return }
    respectsEstimate = respects
    onRespectsEstimateChanged?(respects)
  }

  /// The times a split starts with; `nil` if the task is not on the calendar.
  public func splitDefaults(of taskID: TaskID) -> SplitTimes? {
    splitEditor(of: taskID)?.times
  }

  /// Splits a planned task into two steps that share nothing but the title: A keeps the task, with the times of
  /// `times`, and B is a new task, a copy of this one, that does not repeat and has the length of B. B is put on
  /// the day at its times, so setting the times of either leaves the other alone. With `deferring` B is not put on
  /// the day: it goes back among the candidates. Nothing happens unless A ends after it starts, and B too unless
  /// it is deferred.
  public func splitTask(_ taskID: TaskID, times: SplitTimes, deferring: Bool) {
    guard times.aEnd > times.aStart, deferring || times.bEnd > times.bStart else { return }
    // The copy a split makes is deleted by Undo, and a deleted copy cannot come back, so a split is not redone.
    groupingUndo(redoable: false) {
      let planned = planDate
      guard let step = copyAsStep(of: taskID, minutes: times.bEnd > times.bStart ? times.bEnd - times.bStart : 30)
      else { return }
      if !deferring {
        schedule(step, on: planned)
      }
      setTimes(taskID, start: times.aStart, end: times.aEnd)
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
