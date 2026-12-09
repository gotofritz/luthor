/// An event read from a source calendar and placed on the user's days, ready to be imported: what
/// `Commands.importCalendar` takes. Whoever knows the user's time zone makes these out of the source's events.
public struct ImportedEventDraft: Equatable, Sendable {
  public let uid: String
  public let occurrence: String?
  public let title: String
  public let start: CalendarDate
  public let startMinute: Int?
  public let end: CalendarDate
  public let endMinute: Int?

  public init(
    uid: String, occurrence: String?, title: String, start: CalendarDate, startMinute: Int?, end: CalendarDate,
    endMinute: Int?
  ) {
    self.uid = uid
    self.occurrence = occurrence
    self.title = title
    self.start = start
    self.startMinute = startMinute
    self.end = end
    self.endMinute = endMinute
  }
}

/// What importing a calendar did: the events to write, and the events held from the same calendar in the same
/// stretch of days that the source no longer has.
public struct CalendarImport: Equatable, Sendable {
  public let events: [EventEnvelope]
  /// Events to offer for removal; nothing is removed until `removeImportedEvents` is given them.
  public let missing: [ImportedEventKey]
}

extension Commands {
  /// Imports the events of the calendar `calendarID` that run in `range` into a context. An event already held is
  /// written again only if it changed. Held events of the calendar in the range that the source lacks come back as
  /// `missing`; they stay until `removeImportedEvents` is given them. A draft outside the range, or whose times make
  /// no stretch, is left out.
  public func importCalendar(
    _ drafts: [ImportedEventDraft],
    calendarID: String,
    in contextID: ContextID,
    range: ClosedRange<CalendarDate>,
    log: [EventEnvelope]
  ) throws(CommandError) -> CalendarImport {
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    var offered = Set<ImportedEventKey>()
    var payloads: [EventPayload] = []
    for draft in drafts {
      let event = ImportedEvent(
        key: ImportedEventKey(calendarID: calendarID, uid: draft.uid, occurrence: draft.occurrence),
        contextID: contextID, title: Self.eventTitle(draft.title), start: draft.start, startMinute: draft.startMinute,
        end: draft.end, endMinute: draft.endMinute)
      guard event.isValid, event.start <= range.upperBound, event.end >= range.lowerBound else { continue }
      offered.insert(event.key)
      guard state.importedEvent(event.key) != event else { continue }
      payloads.append(
        .calendarEventImported(
          CalendarEventImported(
            calendarID: calendarID, uid: draft.uid, occurrence: draft.occurrence, contextID: contextID,
            title: event.title, start: event.start, startMinute: event.startMinute, end: event.end,
            endMinute: event.endMinute)))
    }
    let missing = state.importedEventStore.values
      .filter {
        $0.key.calendarID == calendarID && !offered.contains($0.key) && $0.start <= range.upperBound
          && $0.end >= range.lowerBound
      }
      .map(\.key).sorted { ($0.uid, $0.occurrence ?? "") < ($1.uid, $1.occurrence ?? "") }
    return CalendarImport(events: envelopes(payloads, log: log), missing: missing)
  }

  /// Takes the imported events off the days, for the ones the user confirmed the source no longer has. A key with no
  /// event held writes nothing.
  public func removeImportedEvents(_ keys: [ImportedEventKey], log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let payloads = keys.filter { state.importedEvent($0) != nil }.map {
      EventPayload.calendarEventRemoved(
        CalendarEventRemoved(calendarID: $0.calendarID, uid: $0.uid, occurrence: $0.occurrence))
    }
    return envelopes(payloads, log: log)
  }

  private func envelopes(_ payloads: [EventPayload], log: [EventEnvelope]) -> [EventEnvelope] {
    let first = lastLamport(of: log) + 1
    return payloads.enumerated().map { offset, payload in
      EventEnvelope(
        id: EventID(ids.next()), deviceID: deviceID, lamport: first + UInt64(offset), payload: payload,
        writtenAt: clock?.now())
    }
  }

  private static func eventTitle(_ title: String) -> String {
    let title = trimmed(title)
    return title.isEmpty ? "Untitled event" : title
  }
}
