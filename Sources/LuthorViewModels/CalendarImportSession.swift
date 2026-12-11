import LuthorDomain
import Observation

/// What an import did, once it has run.
public enum CalendarImportResult: Equatable, Sendable {
  /// `count` events were written; `missing` are held events of the same calendar in the same days that the file
  /// no longer has, still on their days until the user confirms their removal.
  case imported(count: Int, missing: [ImportedEvent])
}

/// One import of an `.ics` file, from choosing the days to the list of events the file no longer has. The days
/// are held to what the file holds and to the furthest day the settings allow.
@MainActor
@Observable
public final class CalendarImportSession {
  public let name: String
  /// The first and last day any event of the file touches.
  public let sourceRange: ClosedRange<CalendarDate>
  /// The furthest day an import may reach: today plus "Furthest calendar import" months.
  public let latestDay: CalendarDate
  public let guessedZones: Int
  /// Repeating events whose rule is not understood, imported once on their first day.
  public let notExpanded: Int
  public let skipped: Int
  public private(set) var result: CalendarImportResult?

  /// The first day to import, held within the days the file holds and the furthest day allowed.
  public var firstDay: CalendarDate {
    get { chosenFrom }
    set {
      chosenFrom = clamped(newValue)
      if chosenTo < chosenFrom { chosenTo = chosenFrom }
    }
  }
  /// The last day to import.
  public var lastDay: CalendarDate {
    get { chosenTo }
    set {
      chosenTo = clamped(newValue)
      if chosenTo < chosenFrom { chosenFrom = chosenTo }
    }
  }

  // Not `didSet` observers: under `@Observable` an assignment inside one runs it again.
  private var chosenFrom: CalendarDate
  private var chosenTo: CalendarDate

  private let library: LibraryViewModel
  private let contextID: ContextID
  private let drafts: [ImportedEventDraft]

  init(
    library: LibraryViewModel, calendarID: String, contextID: ContextID, conversion: ICSConversion,
    sourceRange: ClosedRange<CalendarDate>, today: CalendarDate, latestDay: CalendarDate
  ) {
    self.library = library
    self.contextID = contextID
    name = calendarID
    drafts = conversion.drafts
    guessedZones = conversion.guessedZones
    notExpanded = conversion.notExpanded
    skipped = conversion.skipped
    self.sourceRange = sourceRange
    self.latestDay = latestDay
    let upper = max(sourceRange.lowerBound, min(sourceRange.upperBound, latestDay))
    bounds = sourceRange.lowerBound...upper
    chosenFrom = min(max(today, bounds.lowerBound), bounds.upperBound)
    chosenTo = bounds.upperBound
  }

  private let bounds: ClosedRange<CalendarDate>

  private func clamped(_ day: CalendarDate) -> CalendarDate {
    min(max(day, bounds.lowerBound), bounds.upperBound)
  }

  /// The held events the calendar no longer has, still on their days; none until the import has run.
  public var missingEvents: [ImportedEvent] {
    guard case .imported(_, let missing)? = result else { return [] }
    return missing
  }

  /// Writes the events of the days chosen; nothing is removed.
  public func importEvents() {
    let done = library.importCalendar(drafts, calendarID: name, in: contextID, range: firstDay...lastDay)
    result = .imported(count: done.count, missing: done.missing)
  }

  /// Takes the events the user confirmed off their days.
  public func removeMissing(_ keys: [ImportedEventKey]) {
    library.removeImportedEvents(keys)
    if case .imported(let count, let missing)? = result {
      let kept = missing.filter { !keys.contains($0.key) }
      result = .imported(count: count, missing: kept)
    }
  }
}

extension CalendarImportSession: Identifiable {
  public nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}
