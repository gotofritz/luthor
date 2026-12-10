extension LibraryState {
  /// Applies an event about a task's mode or its entries. Ignores a task that does not exist or is dropped; an
  /// entry with no text, with minutes below zero or a start below zero is set aside as not allowed.
  mutating func applyEntryEvent(_ payload: EventPayload) {
    switch payload {
    case .taskModeSet(let set):
      updateContent(set.taskID) { $0.mode = set.mode }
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
  }

  private mutating func removeEntry(_ removed: EntryRemoved) {
    guard requireExisting(removed.taskID) else { return }
    guard items[removed.taskID]?.item.entries.contains(where: { $0.id == removed.entryID }) == true else {
      return ignore(.itemMissing)
    }
    updateContent(removed.taskID) { $0.entries.removeAll { $0.id == removed.entryID } }
  }

  /// The mode of the task as it shows and behaves; standalone for one that does not exist. A standalone task that
  /// repeats by a rule, or was made ad hoc before there were modes, is a series: a repeat is a series with a
  /// rule, and stopping the rule makes the task ordinary again.
  public func mode(of taskID: TaskID) -> TaskMode {
    guard let item = items[taskID]?.item else { return .standalone }
    let isStandingTask = repeatRules[taskID] != nil || adHocTasks.contains(taskID)
    return item.mode == .standalone && item.kind == nil && isStandingTask ? .series : item.mode
  }

  /// The mode written on the task itself, without the series that a rule or the old ad hoc flag makes of a
  /// standalone one.
  func storedMode(of taskID: TaskID) -> TaskMode {
    items[taskID]?.item.mode ?? .standalone
  }

  /// Whether the task is a series, which keeps one task open and logs an entry each time it is finished. A project
  /// is not one: a repeating project is still copied.
  func isSeries(_ taskID: TaskID) -> Bool {
    items[taskID]?.item.kind == nil && mode(of: taskID) == .series
  }

  /// The entries of the task, in order; none for one that does not exist.
  public func entries(of taskID: TaskID) -> [TaskEntry] {
    items[taskID]?.item.entries ?? []
  }
}
