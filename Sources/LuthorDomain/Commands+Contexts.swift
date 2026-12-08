// Creating, renaming and deleting a context. In its own file (SwiftLint type_body_length) rather than suppressed.
extension Commands {
  public func createContext(name: String, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let name = try Self.named(name)
    try requireUnique(name, in: libraryState(from: log))
    let eventID = EventID(ids.next())
    return [envelope(eventID, .contextCreated(ContextCreated(contextID: ContextID(ids.next()), name: name)), log: log)]
  }

  public func renameContext(_ contextID: ContextID, to name: String, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let name = try Self.named(name)
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    try requireUnique(name, except: contextID, in: state)
    return [envelope(EventID(ids.next()), .contextRenamed(ContextRenamed(contextID: contextID, name: name)), log: log)]
  }

  /// Deletes the context `contextID` with everything in it.
  /// Refuses the only context there is.
  public func deleteContext(_ contextID: ContextID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    guard state.contexts.count > 1 else { throw .lastContext }
    return [envelope(EventID(ids.next()), .contextDeleted(ContextDeleted(contextID: contextID)), log: log)]
  }

  /// Throws unless no context but `contextID` has this name, in any case.
  private func requireUnique(_ name: String, except id: ContextID? = nil, in state: LibraryState) throws(CommandError) {
    if let existing = state.context(named: name), existing.id != id { throw .duplicateContextName(name) }
  }
}
