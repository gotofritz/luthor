extension LibraryState {
  /// Applies an edit made on an item's card, its mode and entries included. Ignores an item that is dropped; a kind change needs an open one.
  mutating func applyCardEdit(_ payload: EventPayload) {
    switch payload {
    case .taskRenamed(let renamed):
      updateContent(renamed.taskID) { $0.title = renamed.title }
    case .taskNoted(let noted):
      updateContent(noted.taskID) { $0.notes = noted.notes }
    case .taskKindChanged(let changed):
      updateItem(changed.taskID) { $0.kind = changed.kind }
    case .taskModeSet, .entrySet, .entryRemoved:
      applyEntryEvent(payload)
    default:
      break
    }
  }
}
