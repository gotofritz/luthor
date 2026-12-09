extension LibraryState {
  /// Takes the context out of the list with everything in it: its items, tags, plan, blocks, reviews and
  /// settings. Ignores a context that does not exist, and the only context there is.
  mutating func delete(_ deleted: ContextDeleted) {
    let contextID = deleted.contextID
    guard hasContext(contextID) else { return ignore(.contextMissing) }
    guard contexts.count > 1 else { return ignore(.invalidPlacement) }
    contexts.removeAll { $0.id == contextID }
    deletedContexts.insert(contextID)
    remove(Set(items.values.filter { $0.item.contextID == contextID }.map(\.item.id)))
    tagItems.removeAll { $0.contextID == contextID }
    contextSettingOverrides.removeValue(forKey: contextID)
    dayOrders = dayOrders.filter { $0.key.contextID != contextID }
    dayBlocks = dayBlocks.filter { $0.value.contextID != contextID }
    importedEventStore = importedEventStore.filter { $0.value.contextID != contextID }
    eventMatches = eventMatches.filter { importedEventStore[$0.key] != nil }
    reviewRecords.unplannedMinutes = reviewRecords.unplannedMinutes.filter { $0.key.contextID != contextID }
    reviewRecords.reviews = reviewRecords.reviews.filter { $0.key.contextID != contextID }
  }
}
