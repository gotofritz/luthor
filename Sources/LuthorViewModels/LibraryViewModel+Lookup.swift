import LuthorDomain

/// What Find Task by ID found.
public enum ItemLookup: Equatable, Sendable {
  /// One item, now shown.
  case found(TaskID)
  /// No task or project has an ID that starts so.
  case notFound
  /// This many items have an ID that starts so; more of the ID is needed to tell them apart.
  case several(Int)
}

// Matching an ID the diagnostics log names to the task it is, for the Developer menu.
extension LibraryViewModel {
  /// Shows the task or project whose ID is `text` or starts with it, whatever the case: in its context, with the
  /// filter dropped and the item picked, which also finds a completed or dropped one. The log writes the first
  /// eight characters of an ID; a longer or whole ID does as well. Several matches show nothing, but a whole ID
  /// always picks its own item.
  @discardableResult
  public func findItem(byID text: String) -> ItemLookup {
    let matches = state.items(withIDPrefix: text)
    let wanted = text.trimmingCharacters(in: .whitespaces).lowercased()
    guard
      let item = matches.count == 1 ? matches.first : matches.first(where: { $0.id.rawValue.lowercased() == wanted })
    else { return matches.isEmpty ? .notFound : .several(matches.count) }
    if item.contextID != currentContext { showContext(item.contextID) }
    clearFilter()
    if item.kind != nil {
      open(.project(item.id))
    } else {
      reveal(item)
    }
    return .found(item.id)
  }
}
