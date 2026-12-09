/// What expanding the repeating events of a file gave.
public struct ICSExpansion: Equatable, Sendable {
  /// The events, every occurrence of a repeating event one of them.
  public let events: [ICSEvent]
  /// How many repeating events were expanded.
  public let expanded: Int
  /// How many repeating events have a rule that is not understood, and stay as the one event the file holds.
  public let unexpanded: Int
}

/// Expands the repeating events of an `.ics` file into their occurrences. Pure, and with no time zone arithmetic:
/// an occurrence keeps the time of day and the zone of the event's start, as the file writes them, so a weekly
/// 09:00 in Berlin stays 09:00 in Berlin through the change to summer time.
public enum ICSRecurrence {
  /// The events with each repeating one replaced by its occurrences that touch `range`, in order: those the rule
  /// gives, less the dates in `EXDATE`, with an override (an event of the same `UID` whose `RECURRENCE-ID` names
  /// the occurrence) put in place of the occurrence it replaces, under that occurrence's name. An override that
  /// names no occurrence stays an event of its own. A repeating event whose rule is not understood is left as the
  /// one event, and counted.
  public static func expand(_ events: [ICSEvent], in range: ClosedRange<CalendarDate>) -> ICSExpansion {
    var overrideFor: [Int: (series: Int, key: String)] = [:]
    var occurrences: [Int: [ICSEvent]] = [:]
    for (index, event) in events.enumerated() {
      guard let rule = event.recurrence, event.recurrenceID == nil else { continue }
      occurrences[index] = Self.occurrences(of: event, by: rule, in: range)
    }
    // Which override stands in for which occurrence: the first one that names it.
    var replacements: [Int: [String: ICSEvent]] = [:]
    for (index, event) in events.enumerated() {
      guard let target = event.recurrenceDate else { continue }
      for (series, list) in occurrences where events[series].uid == event.uid {
        guard
          let occurrence = list.first(where: { occurrence in
            replacements[series]?[occurrence.recurrenceID ?? ""] == nil
              && Self.same(occurrence.start, target)
          }),
          let key = occurrence.recurrenceID
        else { continue }
        replacements[series, default: [:]][key] = event.named(key)
        overrideFor[index] = (series, key)
        break
      }
    }
    var result: [ICSEvent] = []
    var expanded = 0
    var unexpanded = 0
    for (index, event) in events.enumerated() {
      if let list = occurrences[index] {
        expanded += 1
        result += list.map { replacements[index]?[$0.recurrenceID ?? ""] ?? $0 }
      } else if overrideFor[index] != nil {
        continue
      } else {
        if event.isRecurring && event.recurrenceID == nil { unexpanded += 1 }
        result.append(event)
      }
    }
    return ICSExpansion(events: result, expanded: expanded, unexpanded: unexpanded)
  }

  private static func occurrences(
    of event: ICSEvent, by rule: ICSRecurrenceRule, in range: ClosedRange<CalendarDate>
  ) -> [ICSEvent] {
    let first = event.start.date.daysSinceEpoch
    let span =
      event.end.map { max(0, $0.date.daysSinceEpoch - first) } ?? (event.durationMinutes ?? 0) / 1440
    return rule.days(from: event.start.date, through: range.upperBound)
      .filter { $0.adding(days: span) >= range.lowerBound }
      .compactMap { day -> ICSEvent? in
        let start = ICSDateTime(date: day, time: event.start.time, zone: event.start.zone)
        guard !event.exceptions.contains(where: { same($0, start) }) else { return nil }
        let shift = day.daysSinceEpoch - first
        let end = event.end.map {
          ICSDateTime(date: $0.date.adding(days: shift), time: $0.time, zone: $0.zone)
        }
        return event.occurrence(start: start, end: end)
      }
  }

  /// Whether two times name the same moment as far as the domain can tell without zones: the same day and, for
  /// timed ones, the same wall-clock time when the zones are the same or one is floating; the same day only when
  /// the zones differ.
  private static func same(_ first: ICSDateTime, _ second: ICSDateTime) -> Bool {
    guard first.date == second.date else { return false }
    guard let firstTime = first.time, let secondTime = second.time else {
      return first.time == nil && second.time == nil
    }
    if first.zone == second.zone || first.zone == .floating || second.zone == .floating {
      return firstTime == secondTime
    }
    return true
  }
}

extension ICSEvent {
  /// One occurrence of this repeating event, named by its start.
  fileprivate func occurrence(start: ICSDateTime, end: ICSDateTime?) -> ICSEvent {
    ICSEvent(
      uid: uid, recurrenceID: start.occurrenceKey, summary: summary, start: start, end: end,
      durationMinutes: durationMinutes, isRecurring: false, recurrenceDate: start, isCancelled: isCancelled)
  }

  /// This override under the name of the occurrence it replaces.
  fileprivate func named(_ key: String) -> ICSEvent {
    ICSEvent(
      uid: uid, recurrenceID: key, summary: summary, start: start, end: end, durationMinutes: durationMinutes,
      isRecurring: isRecurring, recurrence: recurrence, exceptions: exceptions, recurrenceDate: recurrenceDate,
      isCancelled: isCancelled)
  }
}

extension ICSDateTime {
  /// The start as an `.ics` file writes it: `20261217`, `20261217T090000` or `20261217T090000Z`. This is the name of
  /// an occurrence, and is what an override's `RECURRENCE-ID` says when it names the same moment in the same zone.
  fileprivate var occurrenceKey: String {
    let digits = date.isoString.filter { $0 != "-" }
    guard let time else { return digits }
    func two(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }
    return digits + "T" + two(time.hour) + two(time.minute) + "00" + (zone == .utc ? "Z" : "")
  }
}
