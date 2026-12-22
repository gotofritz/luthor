extension LibraryState {
  /// Applies an event about a task's entries (the mode events of old logs change nothing). Ignores a task that does not exist or is dropped; an
  /// entry with no text, with minutes below zero or a start below zero is set aside as not allowed.
  mutating func applyEntryEvent(_ payload: EventPayload) {
    switch payload {
    case .taskModeSet:
      break  // A task has no mode any more; the event stays in old logs and changes nothing.
    case .entrySet(let set):
      setEntry(set)
    case .entryRemoved(let removed):
      removeEntry(removed)
    default:
      break
    }
  }

  private mutating func setEntry(_ set: EntrySet) {
    guard !set.text.allSatisfy(\.isWhitespace), (set.minutes ?? 0) >= 0, (set.start ?? 0) >= 0 else {
      return ignore(.invalidPlacement)
    }
    let entry = TaskEntry(
      id: set.entryID, text: set.text, isDone: set.isDone, date: set.date, start: set.start, minutes: set.minutes)
    updateContent(set.taskID) { item in
      if let index = item.entries.firstIndex(where: { $0.id == set.entryID }) {
        item.entries[index] = entry
      } else {
        item.entries.insert(entry, at: min(max(set.position ?? item.entries.count, 0), item.entries.count))
      }
    }
    if set.date != nil, set.isDone != true { notePlannedEstimate(of: set.taskID) }
    dropStaleStart(of: set.taskID)
  }

  private mutating func removeEntry(_ removed: EntryRemoved) {
    guard requireExisting(removed.taskID) else { return }
    guard items[removed.taskID]?.item.entries.contains(where: { $0.id == removed.entryID }) == true else {
      return ignore(.itemMissing)
    }
    updateContent(removed.taskID) { $0.entries.removeAll { $0.id == removed.entryID } }
    dropStaleStart(of: removed.taskID)
  }

  /// Forgets the start a task was given the old way (before blocks) once the task is not on that day any more, so it
  /// does not come back if the task is put on the day again.
  private mutating func dropStaleStart(of taskID: TaskID) {
    guard let start = taskStarts[taskID], !isOn(taskID, day: start.date) else { return }
    taskStarts.removeValue(forKey: taskID)
  }

  /// Whether the task is a task (not a project) that repeats by a rule: one task that stays open however often it is
  /// done. A repeating project is still copied when it is completed.
  public func isRepeatingTask(_ taskID: TaskID) -> Bool {
    items[taskID]?.item.kind == nil && repeatRules[taskID] != nil
  }

  /// The entries of the task, in order; none for one that does not exist.
  public func entries(of taskID: TaskID) -> [TaskEntry] {
    items[taskID]?.item.entries ?? []
  }
}
