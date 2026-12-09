import LuthorDomain

// Matching an imported event to a task: what the day shows of the link, and the commands that change it.
extension LibraryViewModel {
  /// The task an imported event is matched to; `nil` for an event that is an external commitment.
  public func matchedTask(of key: ImportedEventKey) -> TaskItem? {
    observing { $0.matchedTaskItem(of: key) }
  }

  /// The open tasks of the current context whose title holds `text` (any case), in capture order; all of them for
  /// blank text. These are the tasks an event can be matched to.
  public func matchCandidates(matching text: String) -> [TaskItem] {
    let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return observing { $0.context(currentContext).openTasks }
      .filter { wanted.isEmpty || $0.title.localizedCaseInsensitiveContains(wanted) }
  }

  /// Matches an imported event to a task. The match can be undone.
  public func matchEvent(_ key: ImportedEventKey, to taskID: TaskID) {
    perform(reportsFailure: true) { (log) throws(CommandError) in
      try commands.matchImportedEvent(key, to: taskID, log: log)
    }
  }

  /// Takes the match off an imported event. This can be undone.
  public func unmatchEvent(_ key: ImportedEventKey) {
    perform(reportsFailure: true) { (log) throws(CommandError) in
      try commands.unmatchImportedEvent(key, log: log)
    }
  }
}
