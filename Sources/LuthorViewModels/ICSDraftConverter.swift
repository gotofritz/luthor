import Foundation
import LuthorDomain

/// What reading an `.ics` file gave: the drafts ready for `Commands.importCalendar`, and what the import should
/// tell the user it could not do properly.
public struct ICSConversion: Equatable, Sendable {
  public let drafts: [ImportedEventDraft]
  /// Events whose zone name the system does not know, read as floating (the user's own time).
  public let guessedZones: Int
  /// Repeating events whose rule is not understood: only their first occurrence is in `drafts`.
  public let notExpanded: Int
  /// Events with no end or length, which cannot be placed, left out.
  public let skipped: Int
}

/// Places the events of an `.ics` file on the user's days: repeating events are expanded into their occurrences
/// and the zone each time is written in is resolved here, in `timeZone`, and nowhere else.
public struct ICSDraftConverter: Sendable {
  public let timeZone: TimeZone

  public init(timeZone: TimeZone) {
    self.timeZone = timeZone
  }

  /// `events` with each repeating one expanded into its occurrences that touch `range`.
  public func convert(_ events: [ICSEvent], expandingIn range: ClosedRange<CalendarDate>) -> ICSConversion {
    let expansion = ICSRecurrence.expand(events, in: range)
    var drafts: [ImportedEventDraft] = []
    var guessed = 0
    var skipped = 0
    for event in expansion.events where !event.isCancelled {
      let placement = place(event)
      guessed += placement.guessedZone ? 1 : 0
      guard let draft = placement.draft else {
        skipped += 1
        continue
      }
      drafts.append(draft)
    }
    return ICSConversion(
      drafts: drafts, guessedZones: guessed, notExpanded: expansion.unexpanded, skipped: skipped)
  }

  private struct Placement {
    var draft: ImportedEventDraft?
    var guessedZone = false
  }

  private func place(_ event: ICSEvent) -> Placement {
    func draft(
      start: CalendarDate, startMinute: Int?, end: CalendarDate, endMinute: Int?
    ) -> ImportedEventDraft {
      ImportedEventDraft(
        uid: event.uid, occurrence: event.recurrenceID, title: event.summary, start: start,
        startMinute: startMinute, end: end, endMinute: endMinute)
    }
    guard let startTime = event.start.time else {
      let last = event.end.map { max(event.start.date, $0.date.adding(days: -1)) } ?? event.start.date
      return Placement(draft: draft(start: event.start.date, startMinute: nil, end: last, endMinute: nil))
    }
    var guessed = false
    func local(_ date: CalendarDate, _ time: ICSTimeOfDay, _ zone: ICSZone) -> Date? {
      let source: TimeZone
      switch zone {
      case .utc: source = .gmt
      case .floating: source = timeZone
      case .named(let name):
        if let known = TimeZone(identifier: name) {
          source = known
        } else {
          guessed = true
          source = timeZone
        }
      }
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = source
      return calendar.date(
        from: DateComponents(
          year: date.year, month: date.month, day: date.day, hour: time.hour, minute: time.minute))
    }
    guard let startInstant = local(event.start.date, startTime, event.start.zone) else {
      return Placement(guessedZone: guessed)
    }
    let endInstant: Date?
    if let end = event.end, let endTime = end.time {
      endInstant = local(end.date, endTime, end.zone)
    } else if let minutes = event.durationMinutes {
      endInstant = startInstant.addingTimeInterval(Double(minutes) * 60)
    } else {
      endInstant = nil
    }
    guard let endInstant, endInstant > startInstant, let start = day(of: startInstant),
      var end = day(of: endInstant)
    else { return Placement(guessedZone: guessed) }
    if end.minute == 0 && end.date > start.date { end = (end.date.adding(days: -1), 1440) }
    return Placement(
      draft: draft(start: start.date, startMinute: start.minute, end: end.date, endMinute: end.minute),
      guessedZone: guessed)
  }

  private func day(of instant: Date) -> (date: CalendarDate, minute: Int)? {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
    guard let year = parts.year, let month = parts.month, let day = parts.day, let hour = parts.hour,
      let minute = parts.minute, let date = CalendarDate(year: year, month: month, day: day)
    else { return nil }
    return (date, hour * 60 + minute)
  }
}
