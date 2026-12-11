import LuthorDomain

// The daily review: logging the time a day took, closing its review, and the history of estimates. In its
// own file (SwiftLint file_length) rather than suppressed.
extension LibraryViewModel {
  /// Sets the minutes spent on a task on the day shown, or with `nil` clears them. A task that does not
  /// exist changes nothing.
  public func logTime(_ taskID: TaskID, minutes: Int?) {
    let day = planDate
    perform { (log) throws(CommandError) in
      try commands.logTime(taskID: taskID, on: day, minutes: minutes, log: log)
    }
  }

  /// Sets the minutes the current context spent on the day shown on work that was not in the plan, or with
  /// `nil` clears them.
  public func logUnplannedTime(minutes: Int?) {
    let contextID = currentContext
    let day = planDate
    perform { (log) throws(CommandError) in
      try commands.logUnplannedTime(minutes, for: contextID, on: day, log: log)
    }
  }

  /// Whether the review ticks the ended block when it is closed: every ended block is, until the user unticks it.
  public func isConfirmed(_ blockID: BlockID) -> Bool {
    !declinedBlocks.contains(blockID)
  }

  /// Unticks an ended block of the review, so closing it leaves the block and its task as they are (they carry
  /// over), or ticks it again. It writes nothing.
  public func toggleReviewBlock(_ blockID: BlockID) {
    if declinedBlocks.contains(blockID) {
      declinedBlocks.remove(blockID)
    } else {
      declinedBlocks.insert(blockID)
    }
  }

  /// Closes the review of the day shown with a one-line note. A blank note reviews the day with none. The ended
  /// blocks that are ticked in the review are ticked now, each with its default outcome (see
  /// `LibraryState.defaultOutcome(ofBlock:)`); the others carry over. A task that was done and estimated, with no
  /// time logged, is logged at its length now: the review's prefill. One step to undo.
  public func reviewDay(note: String) {
    let contextID = currentContext
    let day = planDate
    let confirmed = review.endedBlocks.map(\.block.id).filter(isConfirmed)
    groupingUndo {
      if !confirmed.isEmpty {
        perform { (log) throws(CommandError) in
          var events: [EventEnvelope] = []
          for blockID in confirmed { events += try commands.confirmBlock(blockID, log: log + events) }
          return events
        }
      }
      let unlogged = state.dayReview(for: contextID, on: day, today: today).done.filter {
        $0.loggedMinutes == nil && $0.task.estimate != nil
      }
      perform { (log) throws(CommandError) in
        var events: [EventEnvelope] = []
        for entry in unlogged {
          events += try commands.logTime(
            taskID: entry.task.id, on: day, minutes: entry.currentMinutes, log: log + events)
        }
        return events + (try commands.reviewDay(of: contextID, on: day, note: note, log: log + events))
      }
    }
  }

  /// What a task was estimated and how long it took; `nil` until it has both.
  public func estimateHistory(ofTask taskID: TaskID) -> EstimateHistory? {
    state.estimateHistory(ofTask: taskID)
  }

  /// What the tasks of a project were estimated and how long they took; `nil` until one has both.
  public func estimateHistory(ofProject projectID: TaskID) -> EstimateHistory? {
    state.estimateHistory(ofProject: projectID)
  }
}
