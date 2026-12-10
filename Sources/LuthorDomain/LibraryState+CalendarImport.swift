/// What identifies an imported event: its calendar, its `UID` and, for one occurrence of a repeating event, its
/// `RECURRENCE-ID`.
public struct ImportedEventKey: Hashable, Sendable, Codable {
  public let calendarID: String
  public let uid: String
  public let occurrence: String?

  public init(calendarID: String, uid: String, occurrence: String?) {
    self.calendarID = calendarID
    self.uid = uid
    self.occurrence = occurrence
  }
}

/// An event imported from a calendar, as a day lists it.
public struct ImportedEvent: Equatable, Sendable, Codable {
  public let key: ImportedEventKey
  public let contextID: ContextID
  public let title: String
  public let start: CalendarDate
  /// Minutes after midnight; `nil` for an event of whole days.
  public let startMinute: Int?
  /// The last day of the event.
  public let end: CalendarDate
  public let endMinute: Int?

  public var isAllDay: Bool { startMinute == nil }

  /// Whether the event runs on `date`, at least in part.
  public func covers(_ date: CalendarDate) -> Bool {
    start <= date && date <= end
  }

  /// Whether the times make a stretch: both or neither, within a day, and the end after the start.
  var isValid: Bool {
    guard start <= end else { return false }
    switch (startMinute, endMinute) {
    case (nil, nil):
      return true
    case (let startMinute?, let endMinute?):
      guard (0..<1440).contains(startMinute), (1...1440).contains(endMinute) else { return false }
      return start < end || startMinute < endMinute
    default:
      return false
    }
  }
}

extension LibraryState {
  /// Ignores an event of a context that does not exist, or whose times make no stretch.
  mutating func applyCalendarImport(_ payload: EventPayload) {
    switch payload {
    case .calendarEventImported(let imported):
      let event = ImportedEvent(
        key: ImportedEventKey(calendarID: imported.calendarID, uid: imported.uid, occurrence: imported.occurrence),
        contextID: imported.contextID, title: imported.title, start: imported.start, startMinute: imported.startMinute,
        end: imported.end, endMinute: imported.endMinute)
      guard hasContext(imported.contextID) else { return ignore(.contextMissing) }
      guard event.isValid else { return ignore(.invalidPlacement) }
      importedEventStore[event.key] = event
    case .calendarEventRemoved(let removed):
      let key = ImportedEventKey(calendarID: removed.calendarID, uid: removed.uid, occurrence: removed.occurrence)
      if importedEventStore.removeValue(forKey: key) == nil { ignore(.itemMissing) }
      eventMatches.removeValue(forKey: key)
    case .calendarEventMatched, .calendarEventUnmatched:
      applyCalendarMatch(payload)
    default:
      break
    }
  }

  /// The imported events of the context that run on `date`: events of whole days first, then by start time.
  public func importedEvents(in contextID: ContextID, on date: CalendarDate) -> [ImportedEvent] {
    importedEventStore.values.filter { $0.contextID == contextID && $0.covers(date) }
      .sorted { Self.listsBefore($0, $1) }
  }

  /// The keys of the events imported from one calendar.
  public func importedEventKeys(ofCalendar calendarID: String) -> Set<ImportedEventKey> {
    Set(importedEventStore.keys.filter { $0.calendarID == calendarID })
  }

  /// The imported event with this identity, if one is held.
  public func importedEvent(_ key: ImportedEventKey) -> ImportedEvent? {
    importedEventStore[key]
  }

  private static func listsBefore(_ lhs: ImportedEvent, _ rhs: ImportedEvent) -> Bool {
    (lhs.startMinute ?? -1, lhs.key.uid, lhs.key.occurrence ?? "") < (
      rhs.startMinute ?? -1, rhs.key.uid, rhs.key.occurrence ?? ""
    )
  }
}
