/// Why replay set an event aside without changing the state. Events are never edited or deleted: an ignored event
/// stays in the log and is simply counted here.
public enum IgnoredReason: String, CaseIterable, Sendable, Comparable, Codable {
  /// The event names an item that does not exist (never captured, or deleted).
  case itemMissing
  /// The event names an item that is dropped, and a dropped item takes no edits.
  case itemDropped
  /// The event needs an open item and the item is completed, dropped, or was taken along by another's completion.
  case itemNotOpen
  /// The event makes something that already exists: an item, a context, a tag or a repeat's next task.
  case alreadyExists
  /// The event names a context that does not exist.
  case contextMissing
  /// The event names a tag that does not exist, or one of another context than the item's.
  case tagMissing
  /// The event asks for a place the state does not allow: a parent that is not open or is in another context, a
  /// loop, a day the task is not planned for, a delegated task, a block that does not fit in a day.
  case invalidPlacement
  /// The event sets a setting this build does not know.
  case unknownSetting

  public static func < (lhs: IgnoredReason, rhs: IgnoredReason) -> Bool {
    allCases.firstIndex(of: lhs).map { left in allCases.firstIndex(of: rhs).map { left < $0 } ?? false } ?? false
  }

  /// A short phrase for a list of counts.
  public var summary: String {
    switch self {
    case .itemMissing: "item does not exist"
    case .itemDropped: "item is dropped"
    case .itemNotOpen: "item is not open"
    case .alreadyExists: "already exists"
    case .contextMissing: "context does not exist"
    case .tagMissing: "tag does not exist"
    case .invalidPlacement: "not allowed where it is"
    case .unknownSetting: "unknown setting"
    }
  }
}

extension LibraryState {
  /// How many events replay ignored, by reason; a reason with none is not here.
  public var ignoredEventCount: Int {
    ignoredEvents.values.reduce(0, +)
  }

  mutating func ignore(_ reason: IgnoredReason) {
    ignoredEvents[reason, default: 0] += 1
  }

  /// Whether the item is open; if not, counts the event as ignored, for the reason the item is not open.
  mutating func requireOpen(_ id: TaskID) -> Bool {
    guard let stored = items[id] else { return ignored(.itemMissing) }
    guard stored.status.isOpen else { return ignored(.itemNotOpen) }
    return true
  }

  /// Whether the item exists and is not dropped; if not, counts the event as ignored.
  mutating func requireExisting(_ id: TaskID) -> Bool {
    guard let stored = items[id] else { return ignored(.itemMissing) }
    guard !stored.status.isDropped else { return ignored(.itemDropped) }
    return true
  }

  /// Counts an ignored event and answers `false`, so a guard can say `guard cond else { return ignore… }`.
  private mutating func ignored(_ reason: IgnoredReason) -> Bool {
    ignore(reason)
    return false
  }
}
