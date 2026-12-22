import LuthorDomain

// Repeating tasks: giving a task a rule, skipping one occurrence, and stopping the series. Finishing an occurrence
// of a series is `complete(_:)`. In its own file (SwiftLint file_length) rather than suppressed.
extension LibraryViewModel {
  /// How a task repeats; `nil` if it does not.
  public func repeatRule(of taskID: TaskID) -> RepeatRule? {
    observing { $0.repeatRule(of: taskID) }
  }

  /// Makes a task repeat by `rule`, or with `nil` stops it. A repeat never gives the task a Deadline.
  public func setRepeat(_ taskID: TaskID, to rule: RepeatRule?) {
    perform { (log) throws(CommandError) in
      try commands.setRepeat(taskID: taskID, to: rule, today: clock(), log: log)
    }
  }

  /// Clears a task's Deadline. A repeat stays as it was.
  public func clearDue(_ taskID: TaskID) {
    perform { (log) throws(CommandError) in
      try commands.setDue(taskID: taskID, to: nil, isHard: false, log: log)
    }
  }

  /// Makes a task stop repeating; it stays, with its due date.
  public func stopRepeating(_ taskID: TaskID) {
    setRepeat(taskID, to: nil)
  }

  /// Passes over this occurrence of a repeating task: its due date moves on by the rule, with no entry.
  public func skip(_ taskID: TaskID) {
    let day = clock()
    perform { (log) throws(CommandError) in try commands.skip(taskID: taskID, today: day, log: log) }
  }

  /// Skips the selected task and selects the one that takes its place.
  public func skipSelected() {
    replaceSelected(skip)
  }
}
