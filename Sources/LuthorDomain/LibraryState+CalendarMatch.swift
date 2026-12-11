extension LibraryState {
  /// Ignores a match for an event that is not held or a task that does not exist, and an unmatch of an event that
  /// is not matched.
  mutating func applyCalendarMatch(_ payload: EventPayload) {
    switch payload {
    case .calendarEventMatched(let matched):
      let key = ImportedEventKey(calendarID: matched.calendarID, uid: matched.uid, occurrence: matched.occurrence)
      guard importedEventStore[key] != nil, items[matched.taskID] != nil else { return ignore(.itemMissing) }
      eventMatches[key] = matched.taskID
    case .calendarEventUnmatched(let unmatched):
      let key = ImportedEventKey(
        calendarID: unmatched.calendarID, uid: unmatched.uid, occurrence: unmatched.occurrence)
      if eventMatches.removeValue(forKey: key) == nil { ignore(.itemMissing) }
    default:
      break
    }
  }

  /// The matches that stand, one for each imported event matched, for a compaction to write again: matching an
  /// event again changes it, and deleting its task takes the match, so only the events that survive say which.
  public var standingMatches: [CalendarEventMatched] {
    eventMatches.map {
      CalendarEventMatched(
        calendarID: $0.key.calendarID, uid: $0.key.uid, occurrence: $0.key.occurrence, taskID: $0.value)
    }
    .sorted { ($0.calendarID, $0.uid, $0.occurrence ?? "") < ($1.calendarID, $1.uid, $1.occurrence ?? "") }
  }

  /// The task this imported event is matched to; `nil` for an event that is an external commitment.
  public func matchedTask(of key: ImportedEventKey) -> TaskID? {
    eventMatches[key]
  }

  /// The imported events matched to the task, earliest first.
  public func matchedEvents(of taskID: TaskID) -> [ImportedEvent] {
    eventMatches.filter { $0.value == taskID }.compactMap { importedEventStore[$0.key] }
      .sorted { ($0.start, $0.startMinute ?? -1, $0.key.uid) < ($1.start, $1.startMinute ?? -1, $1.key.uid) }
  }
}

extension LibraryState {
  /// The task this imported event is matched to, as the task is now; `nil` for an event that is not matched.
  public func matchedTaskItem(of key: ImportedEventKey) -> TaskItem? {
    eventMatches[key].flatMap { items[$0]?.item }
  }
}
