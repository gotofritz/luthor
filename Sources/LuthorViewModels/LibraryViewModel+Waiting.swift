import LuthorDomain

/// Which of the two a task's menu offers: hand it to someone, or take it back. Never both.
public enum WaitMenuChoice: Equatable, Sendable {
  case waitFor
  case stopWaiting
}

extension LibraryViewModel {
  /// Wait for… while the task is not waiting, Stop Waiting while it is.
  public func waitMenuChoice(of taskID: TaskID) -> WaitMenuChoice {
    isWaiting(taskID) ? .stopWaiting : .waitFor
  }

  /// Whether the task is waiting for someone, so its menu offers Stop Waiting.
  public func isWaiting(_ taskID: TaskID) -> Bool {
    state.delegation(of: taskID) != nil
  }

  /// Sets or clears the follow-up day of a task that is waiting for someone, keeping who and since when. A task that
  /// is not waiting is left alone.
  public func setFollowUp(of taskID: TaskID, to day: CalendarDate?) {
    guard let delegation = waiting.first(where: { $0.task.id == taskID })?.delegation else { return }
    perform { (log) throws(CommandError) in
      try commands.delegate(
        taskID: taskID, to: delegation.person, since: delegation.since, followUp: day, log: log)
    }
  }

  /// The events that end the wait of a task about to be planned, with the note that it stopped waiting; none when it
  /// is not waiting or is not planned by this call (clearing a start plans nothing). Planning takes a waiting task back by itself, so this is written first to say so in the notes.
  func endingWait(of taskID: TaskID, whenPlanned planned: Bool = true, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard planned, state.delegation(of: taskID) != nil else { return [] }
    return try commands.reclaim(taskID: taskID, on: today, log: log)
  }
}
