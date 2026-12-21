import LuthorDomain

// Blocks of tasks on the day shown: putting one on, ticking it. In its own file (SwiftLint file_length) rather than
// suppressed.
extension LibraryViewModel {
  /// Puts a block of the task on the day shown, from `start` to `end`. The task may have several blocks on a day. A
  /// task planned for no day is planned for this one. Nothing happens unless the end is after the start.
  public func addBlock(forTask taskID: TaskID, start: Int, end: Int) {
    let day = planDate
    perform { (log) throws(CommandError) in
      try commands.addBlock(forTask: taskID, on: day, start: start, end: end, log: log)
    }
  }

  /// Ticks a block as done: it is locked in its place. The step or occurrence the block is for is ticked with it,
  /// with the block's day, start and length; no entry is added, and the task stays open.
  public func tickBlock(_ blockID: BlockID) {
    perform { (log) throws(CommandError) in try commands.tickBlock(blockID, isDone: true, log: log) }
  }

  /// Ticks a block that is not ticked and unticks one that is, as a checkbox does.
  public func toggleBlock(_ blockID: BlockID) {
    guard let block = state.block(blockID)?.block else { return }
    if block.isDone { untickBlock(blockID) } else { tickBlock(blockID) }
  }

  /// Ticks a block of a task in steps mode and logs its step: Done for now leaves the task open, Finished completes
  /// it and drops the steps not ticked.
  public func tickBlock(_ blockID: BlockID, as outcome: StepOutcome) {
    perform { (log) throws(CommandError) in try commands.completeBlock(blockID, as: outcome, log: log) }
  }

  /// Whether ticking the block would finish its task unless the user chooses the other outcome: only a standalone
  /// task's block does, a multiple task's tick is always Done for now.
  public func finishesTask(byTicking blockID: BlockID) -> Bool {
    state.defaultOutcome(ofBlock: blockID) == .finished
  }

  /// The done tasks standing on the calendar of the day shown, each once and none already listed: a click on one
  /// shows its card, so it is listed even while completed items are hidden.
  func doneTasksOnTheDay(besides listed: [TaskItem]) -> [TaskItem] {
    var seen = Set(listed.map(\.id))
    return plan.done.map(\.task).filter { seen.insert($0.id).inserted }
  }

  /// The completed items shown, and on Today the completed tasks standing on its calendar too, so their cards say
  /// they are completed and can be reopened.
  func withDoneOnTheDay(_ completed: Completion, of context: ContextState) -> Completion {
    guard section == .today else { return completed }
    let doneIDs = Set(plan.done.map(\.task.id))
    let shown = Set(completed.tasks.map(\.item.id))
    var result = completed
    result.tasks += context.completedTasks.filter { doneIDs.contains($0.item.id) && !shown.contains($0.item.id) }
    return result
  }

  /// Whether the task is completed, as the tasks of the day's calendar that are done are marked.
  public func isCompleted(_ taskID: TaskID) -> Bool {
    completedTaskIDs.contains(taskID)
  }

  /// Takes a finished block back: reopens a completed task, whether or not its block is known, or unticks the
  /// block of a task that is still open.
  public func undoFinished(_ taskID: TaskID, block blockID: BlockID?) {
    if isCompleted(taskID) {
      reopen(taskID)
    } else if let blockID {
      untickBlock(blockID)
    }
  }

  /// Unticks a block, so it can move again.
  public func untickBlock(_ blockID: BlockID) {
    perform { (log) throws(CommandError) in try commands.tickBlock(blockID, isDone: false, log: log) }
  }

  /// Whether the task can have another block: a multiple task that is still open can, and so can a standalone one with
  /// no open block (a ticked block is history); a standalone task has one open block at most. A completed task in
  /// multiple mode cannot (reopen it), but a completed standalone one can: it is taken on as a multiple task.
  public func canAddAnotherBlock(of taskID: TaskID) -> Bool {
    if isCompletedStandalone(taskID) { return true }
    guard state.context(currentContext).openTasks.contains(where: { $0.id == taskID }) else { return false }
    return mode(of: taskID) != .standalone || !state.blocks(of: taskID).contains { !$0.block.isDone }
  }

  private func isCompletedStandalone(_ taskID: TaskID) -> Bool {
    state.context(currentContext).completedTasks.contains { $0.item.id == taskID && $0.isReopenable }
      && mode(of: taskID) == .standalone
  }

  /// Puts another block of the task on the day shown, as long as its estimate (the context's default while it has
  /// none), in the first gap after its latest block on the day (a task with none: from now on today, else from the day start). Nothing happens when the day has no
  /// room left. On a completed standalone task it takes the task on as multiple: its done block becomes an entry
  /// ticked, it is reopened, and the new block is for a new entry, all one step to undo.
  public func addAnotherBlock(of taskID: TaskID) {
    guard canAddAnotherBlock(of: taskID) else { return }
    let context = state.context(currentContext)
    let task =
      context.openTasks.first(where: { $0.id == taskID }) ?? context.completedTasks.first { $0.item.id == taskID }?.item
    guard let task else { return }
    let length = task.estimate ?? settings(of: currentContext).defaultEstimateMinutes
    let day = planDate
    let layout = plan.layout()
    let taken =
      layout.slots.map { ($0.start, $0.end) } + layout.done.map { ($0.start, $0.end) }
      + layout.blocks.map { ($0.start, $0.end) } + plan.events.map { ($0.start, $0.end) }
    let earliest = day == today ? max(plan.dayStart, minuteOfDay) : plan.dayStart
    var start = max(earliest, state.blocks(of: taskID, on: day).map(\.end).max() ?? 0)
    while let clash = taken.first(where: { $0.0 < start + length && $0.1 > start }) { start = clash.1 }
    guard start + length <= dayLimit else { return }
    if isCompletedStandalone(taskID) {
      let doneBlock = state.blocks(of: taskID).last?.block.id
      perform { (log) throws(CommandError) in
        try commands.addBlockToCompleted(
          taskID: taskID, doneBlock: doneBlock, on: day, hours: DayHours(start: start, end: start + length), log: log)
      }
    } else {
      addBlock(forTask: taskID, start: start, end: start + length)
    }
  }

  /// Puts a block of untracked time, such as lunch, on the day shown. A blank title makes it a Break; hours
  /// that do not fit a day change nothing.
  public func addBlock(title: String, start: Int, end: Int) {
    let contextID = currentContext
    let day = planDate
    perform { (log) throws(CommandError) in
      try commands.addBlock(
        title: title, hours: DayHours(start: start, end: end), for: contextID, on: day, log: log)
    }
  }

  /// Changes a block's times, and an untracked block's title.
  /// A task with a time of its own that the block now overlaps moves to make room, and keeps its new place.
  public func updateBlock(_ blockID: BlockID, title: String, start: Int, end: Int) {
    guard let held = state.block(blockID)?.block else { return }
    let day = planDate
    blockPreview = nil
    let before = dayLayout(moving: nil, to: 0, block: nil)
    let after = dayLayout(
      moving: nil, to: 0,
      block: DayBlock(
        id: blockID, title: held.taskID == nil ? title : held.title, start: start, end: end, taskID: held.taskID,
        isDone: held.isDone, entryID: held.entryID))
    perform { (log) throws(CommandError) in
      let changed = try commands.updateBlock(blockID, title: title, start: start, end: end, log: log)
      return try changed + keepPushed(after, from: before, except: [blockID.rawValue], on: day, log: log + changed)
    }
  }

  /// Moves a block, of a task or untracked, to start at `start`, keeping its length; it stops at the end of the day.
  public func moveBlock(_ blockID: BlockID, toStart start: Int) {
    guard let moved = block(blockID, movedTo: start) else { return }
    updateBlock(blockID, title: moved.title, start: moved.start, end: moved.end)
  }

  /// Shows a block being dragged at `start`; the tasks around it make room until the drop.
  public func previewBlock(_ blockID: BlockID, toStart start: Int) {
    blockPreview = block(blockID, movedTo: start)
  }

  private func block(_ blockID: BlockID, movedTo start: Int) -> DayBlock? {
    // A ticked block of an untracked time stays; a ticked block of a task moves like any other.
    guard let block = state.block(blockID)?.block, !block.isDone || block.taskID != nil else { return nil }
    let length = block.end - block.start
    let newStart = min(max(start, 0), dayLimit - length)
    return block.timed(start: newStart, end: newStart + length)
  }

  /// Takes a block off the day shown.
  public func removeBlock(_ blockID: BlockID) {
    perform { (log) throws(CommandError) in try commands.removeBlock(blockID, log: log) }
  }
}
