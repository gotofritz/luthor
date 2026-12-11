extension LibraryState {
  /// Every task and project, open, completed or dropped and in any context, whose ID starts with `prefix`
  /// (whatever the case), in capture order. A blank prefix finds nothing. This is how an ID the diagnostics log
  /// names (its first eight characters) is matched to an item.
  public func items(withIDPrefix prefix: String) -> [TaskItem] {
    var start = Substring(prefix)
    while start.first?.isWhitespace == true { start.removeFirst() }
    while start.last?.isWhitespace == true { start.removeLast() }
    guard !start.isEmpty else { return [] }
    let wanted = start.lowercased()
    return order.compactMap { id in
      id.rawValue.lowercased().hasPrefix(wanted) ? items[id]?.item : nil
    }
  }
}
