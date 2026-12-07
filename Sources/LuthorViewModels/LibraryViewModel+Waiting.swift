import LuthorDomain

extension LibraryViewModel {
  /// Sets or clears the follow-up day of a task that is waiting for someone, keeping who and since when. A task that
  /// is not waiting is left alone.
  public func setFollowUp(of taskID: TaskID, to day: CalendarDate?) {
    guard let delegation = waiting.first(where: { $0.task.id == taskID })?.delegation else { return }
    perform { (log) throws(CommandError) in
      try commands.delegate(
        taskID: taskID, to: delegation.person, since: delegation.since, followUp: day, log: log)
    }
  }
}
