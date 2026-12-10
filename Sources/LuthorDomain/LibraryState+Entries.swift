extension LibraryState {
  /// Applies an event about a task's mode or its entries. Ignores a task that does not exist or is dropped; an
  /// entry with no text, or with minutes below zero, is set aside as not allowed.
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
    guard !set.text.allSatisfy(\.isWhitespace), (set.minutes ?? 0) >= 0 else { return ignore(.invalidPlacement) }
    let entry = TaskEntry(id: set.entryID, text: set.text, isDone: set.isDone, date: set.date, minutes: set.minutes)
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

  /// The mode of the task; standalone for one that does not exist.
  public func mode(of taskID: TaskID) -> TaskMode {
    items[taskID]?.item.mode ?? .standalone
  }

  /// The entries of the task, in order; none for one that does not exist.
  public func entries(of taskID: TaskID) -> [TaskEntry] {
    items[taskID]?.item.entries ?? []
  }
}
