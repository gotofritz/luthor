/// The zone an `.ics` time is written in.
public enum ICSZone: Equatable, Sendable {
  /// A trailing `Z`.
  case utc
  /// A `TZID` parameter; the name is the one in the file, not checked here.
  case named(String)
  /// No zone: the wall-clock time of whoever reads it.
  case floating
}

/// A time of day, to the minute.
public struct ICSTimeOfDay: Equatable, Sendable {
  public let hour: Int
  public let minute: Int

  public init(hour: Int, minute: Int) {
    self.hour = hour
    self.minute = minute
  }

  public var minuteOfDay: Int { hour * 60 + minute }
}

/// A date, or a date and time, as an `.ics` file writes it. No time zone arithmetic happens in the domain: the
/// zone is kept for whoever knows the user's.
public struct ICSDateTime: Equatable, Sendable {
  public let date: CalendarDate
  /// `nil` for a date with no time (an all-day event).
  public let time: ICSTimeOfDay?
  public let zone: ICSZone

  public init(date: CalendarDate, time: ICSTimeOfDay?, zone: ICSZone) {
    self.date = date
    self.time = time
    self.zone = zone
  }
}

/// One `VEVENT` of an `.ics` file.
public struct ICSEvent: Equatable, Sendable {
  public let uid: String
  /// The `RECURRENCE-ID` as written, for an override of one occurrence of a recurring event; `nil` otherwise.
  public let recurrenceID: String?
  public let summary: String
  public let start: ICSDateTime
  public let end: ICSDateTime?
  /// The `DURATION`, in minutes, when the event has one in place of an end.
  public let durationMinutes: Int?
  /// Whether the event has a repeat rule: the file holds the first occurrence only.
  public let isRecurring: Bool
  /// The repeat rule, when there is one that `ICSRecurrence` can expand; `nil` for a rule it cannot read.
  public let recurrence: ICSRecurrenceRule?
  /// The occurrences of a repeating event that were taken out (`EXDATE`).
  public let exceptions: [ICSDateTime]
  /// The `RECURRENCE-ID` read as a date, when it can be.
  public let recurrenceDate: ICSDateTime?
  public let isCancelled: Bool

  public var isAllDay: Bool { start.time == nil }

  init(
    uid: String, recurrenceID: String?, summary: String, start: ICSDateTime, end: ICSDateTime?,
    durationMinutes: Int?, isRecurring: Bool, recurrence: ICSRecurrenceRule? = nil,
    exceptions: [ICSDateTime] = [], recurrenceDate: ICSDateTime? = nil, isCancelled: Bool
  ) {
    self.uid = uid
    self.recurrenceID = recurrenceID
    self.summary = summary
    self.start = start
    self.end = end
    self.durationMinutes = durationMinutes
    self.isRecurring = isRecurring
    self.recurrence = recurrence
    self.exceptions = exceptions
    self.recurrenceDate = recurrenceDate
    self.isCancelled = isCancelled
  }
}

/// Reads the events out of the text of an `.ics` file (RFC 5545). Pure: no time zones are resolved and nothing
/// repeats; an event it cannot make sense of is left out, never an error.
public enum ICSParser {
  public static func parse(_ text: String) -> [ICSEvent] {
    var events: [ICSEvent] = []
    var components: [String] = []
    var properties: [Property] = []
    for line in unfolded(text) {
      guard let property = Property(line) else { continue }
      switch property.name {
      case "BEGIN":
        components.append(property.value.uppercased())
        if components.last == "VEVENT" && components.count == 2 { properties = [] }
      case "END":
        if components == ["VCALENDAR", "VEVENT"], let event = event(from: properties) { events.append(event) }
        _ = components.popLast()
      default:
        if components == ["VCALENDAR", "VEVENT"] { properties.append(property) }
      }
    }
    return events
  }

  private static func event(from properties: [Property]) -> ICSEvent? {
    func first(_ name: String) -> Property? { properties.first { $0.name == name } }
    guard let uid = first("UID")?.value, !uid.isEmpty,
      let start = first("DTSTART").flatMap(dateTime)
    else { return nil }
    let exceptions = properties.filter { $0.name == "EXDATE" }.flatMap { property in
      property.value.split(separator: ",").compactMap {
        dateTime(Property(name: property.name, parameters: property.parameters, value: String($0)))
      }
    }
    return ICSEvent(
      uid: uid,
      recurrenceID: first("RECURRENCE-ID")?.value,
      summary: first("SUMMARY").map { unescaped($0.value) } ?? "",
      start: start,
      end: first("DTEND").flatMap(dateTime),
      durationMinutes: first("DURATION").flatMap { minutes(ofDuration: $0.value) },
      isRecurring: first("RRULE") != nil,
      recurrence: first("RRULE").flatMap { ICSRecurrenceRule($0.value) },
      exceptions: exceptions,
      recurrenceDate: first("RECURRENCE-ID").flatMap(dateTime),
      isCancelled: first("STATUS")?.value.uppercased() == "CANCELLED")
  }

  /// The lines of the text, with a line that starts with a space or tab joined onto the one before it.
  private static func unfolded(_ text: String) -> [String] {
    var lines: [String] = []
    for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
      if line.first == " " || line.first == "\t", !lines.isEmpty {
        lines[lines.count - 1] += line.dropFirst()
      } else {
        lines.append(String(line))
      }
    }
    return lines
  }

  private static func dateTime(_ property: Property) -> ICSDateTime? {
    let digits = Array(property.value.utf8)
    let isUTC = digits.last == UInt8(ascii: "Z")
    let body = isUTC ? Array(digits.dropLast()) : digits
    guard let date = date(body.prefix(8)) else { return nil }
    if body.count == 8 { return ICSDateTime(date: date, time: nil, zone: .floating) }
    guard body.count == 15, body[8] == UInt8(ascii: "T"),
      let hour = number(body[9..<11]), let minute = number(body[11..<13]), number(body[13..<15]) != nil,
      hour < 24, minute < 60
    else { return nil }
    let zone: ICSZone =
      isUTC ? .utc : property.parameters["TZID"].map { .named($0) } ?? .floating
    return ICSDateTime(date: date, time: ICSTimeOfDay(hour: hour, minute: minute), zone: zone)
  }

  static func date(_ digits: ArraySlice<UInt8>) -> CalendarDate? {
    guard digits.count == 8, let year = number(digits.prefix(4)),
      let month = number(digits.dropFirst(4).prefix(2)), let day = number(digits.dropFirst(6))
    else { return nil }
    return CalendarDate(year: year, month: month, day: day)
  }

  private static func number(_ digits: ArraySlice<UInt8>) -> Int? {
    guard !digits.isEmpty, digits.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else {
      return nil
    }
    return digits.reduce(0) { $0 * 10 + Int($1 - UInt8(ascii: "0")) }
  }

  /// `P1DT2H30M`, `PT45M`, `P1W`: whole minutes; `nil` for a negative or unreadable duration.
  private static func minutes(ofDuration text: String) -> Int? {
    var rest = Array(text.utf8)[...]
    if rest.first == UInt8(ascii: "+") { rest = rest.dropFirst() }
    guard rest.first == UInt8(ascii: "P") else { return nil }
    rest = rest.dropFirst()
    var total = 0
    var count = 0
    var inTime = false
    var seen = false
    for byte in rest {
      switch byte {
      case UInt8(ascii: "T"):
        inTime = true
      case UInt8(ascii: "0")...UInt8(ascii: "9"):
        count = count * 10 + Int(byte - UInt8(ascii: "0"))
        seen = true
      default:
        guard seen else { return nil }
        switch (Character(UnicodeScalar(byte)), inTime) {
        case ("W", false): total += count * 7 * 1440
        case ("D", false): total += count * 1440
        case ("H", true): total += count * 60
        case ("M", true): total += count
        case ("S", true): break
        default: return nil
        }
        count = 0
        seen = false
      }
    }
    return seen ? nil : total
  }

  private static func unescaped(_ text: String) -> String {
    var result = ""
    var escaped = false
    for character in text {
      if escaped {
        result.append(character == "n" || character == "N" ? "\n" : character)
        escaped = false
      } else if character == "\\" {
        escaped = true
      } else {
        result.append(character)
      }
    }
    return result
  }

  /// One content line: `NAME;PARAM=value:value`, the name in upper case.
  private struct Property {
    let name: String
    let parameters: [String: String]
    let value: String

    init(name: String, parameters: [String: String], value: String) {
      self.name = name
      self.parameters = parameters
      self.value = value
    }

    init?(_ line: String) {
      var inQuotes = false
      var colon: String.Index?
      for index in line.indices {
        if line[index] == "\"" { inQuotes.toggle() }
        if line[index] == ":" && !inQuotes {
          colon = index
          break
        }
      }
      guard let colon else { return nil }
      var parts: [String] = []
      var current = ""
      inQuotes = false
      for character in line[..<colon] {
        if character == "\"" { inQuotes.toggle() }
        if character == ";" && !inQuotes {
          parts.append(current)
          current = ""
        } else {
          current.append(character)
        }
      }
      parts.append(current)
      name = parts[0].uppercased()
      var parameters: [String: String] = [:]
      for part in parts.dropFirst() {
        guard let equals = part.firstIndex(of: "=") else { continue }
        let key = part[..<equals].uppercased()
        let value = part[part.index(after: equals)...].filter { $0 != "\"" }
        parameters[key] = value
      }
      self.parameters = parameters
      value = String(line[line.index(after: colon)...])
    }
  }
}
