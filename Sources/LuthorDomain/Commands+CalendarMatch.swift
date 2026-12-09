extension Commands {
  /// Matches an imported event to a task, which takes the place of the one it was matched to. Writes nothing when
  /// the event is matched to that task already.
  public func matchImportedEvent(
    _ key: ImportedEventKey, to taskID: TaskID, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.importedEvent(key) != nil else { throw .noImportedEvent(key) }
    guard state.hasTask(taskID) else { throw .unknownTask(taskID) }
    guard state.matchedTask(of: key) != taskID else { return [] }
    return envelopes(
      [
        .calendarEventMatched(
          CalendarEventMatched(calendarID: key.calendarID, uid: key.uid, occurrence: key.occurrence, taskID: taskID))
      ], log: log)
  }

  /// Takes the match off an imported event. Writes nothing for an event that is not matched.
  public func unmatchImportedEvent(_ key: ImportedEventKey, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard libraryState(from: log).matchedTask(of: key) != nil else { return [] }
    return envelopes(
      [
        .calendarEventUnmatched(
          CalendarEventUnmatched(calendarID: key.calendarID, uid: key.uid, occurrence: key.occurrence))
      ], log: log)
  }
}
