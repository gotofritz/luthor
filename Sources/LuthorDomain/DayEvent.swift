/// An imported calendar event as one day shows it: a timed event cut to the minutes of the day it covers.
public struct DayEvent: Equatable, Identifiable, Sendable {
  public let key: ImportedEventKey
  public let title: String
  /// Minutes after midnight; an event that began on an earlier day starts at 0.
  public let start: Int
  /// Minutes after midnight; an event that goes on past the day ends at 1440.
  public let end: Int

  public var id: ImportedEventKey { key }

  public init(key: ImportedEventKey, title: String, start: Int, end: Int) {
    self.key = key
    self.title = title
    self.start = start
    self.end = end
  }
}

extension ImportedEvent {
  /// The part of a timed event that falls on `date`; `nil` for an event of whole days or one that is not on it.
  func dayEvent(on date: CalendarDate) -> DayEvent? {
    guard covers(date), let startMinute, let endMinute else { return nil }
    return DayEvent(
      key: key, title: title, start: start == date ? startMinute : 0, end: end == date ? endMinute : 1440)
  }
}

extension LibraryState {
  /// The timed imported events of the context on `date`, earliest first, each cut to the day.
  public func dayEvents(in contextID: ContextID, on date: CalendarDate) -> [DayEvent] {
    importedEvents(in: contextID, on: date).compactMap { $0.dayEvent(on: date) }
      .sorted { ($0.start, $0.end) < ($1.start, $1.end) }
  }
}
