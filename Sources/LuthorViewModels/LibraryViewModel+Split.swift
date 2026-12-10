import LuthorDomain

// Splitting a planned task into steps on the day shown. In its own file (SwiftLint file_length) rather than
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

  /// Splits a task into steps on the day shown: the task goes into steps mode, and part A, the times of `times`, is a
  /// block for one step (the block `blockID` if given) and part B another step with a block of its times right after
  /// it. With `deferring` B is a step with no block, to schedule later. It is one task, no copy; see
  /// `Commands.splitIntoSteps`. Nothing happens unless A ends after it starts, and B too unless it is deferred.
  public func splitTask(_ taskID: TaskID, times: SplitTimes, deferring: Bool, keeping blockID: BlockID? = nil) {
    guard times.aEnd > times.aStart, deferring || times.bEnd > times.bStart else { return }
    let day = planDate
    let second = deferring ? nil : DayHours(start: times.bStart, end: times.bEnd)
    perform { (log) throws(CommandError) in
      try commands.splitIntoSteps(
        taskID: taskID, on: day, first: DayHours(start: times.aStart, end: times.aEnd), second: second,
        keeping: blockID, log: log)
    }
  }
}
