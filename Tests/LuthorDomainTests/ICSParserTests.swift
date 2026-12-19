import LuthorDomain
import Testing

private func calendar(_ events: String...) -> String {
  (["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Test//EN"] + events + ["END:VCALENDAR"]).joined(separator: "\r\n")
    + "\r\n"
}

private func event(_ lines: String...) -> String {
  (["BEGIN:VEVENT"] + lines + ["END:VEVENT"]).joined(separator: "\r\n")
}

@Suite("When an .ics file is read")
struct ICSParserTests {
  @Test(
    "an event with a UTC start and end gives its UID, title and times",
    .scenario("calendar-import", "A timed event in UTC"))
  func aTimedEventInUTC() throws {
    let text = calendar(
      event(
        "UID:abc-1@example.com", "DTSTART:20261210T090000Z", "DTEND:20261210T093000Z", "SUMMARY:Standup"))

    let events = ICSParser.parse(text)

    let first = try #require(events.first)
    #expect(events.count == 1)
    #expect(first.uid == "abc-1@example.com")
    #expect(first.summary == "Standup")
    #expect(first.start == ICSDateTime(date: date("2026-12-10"), time: .init(hour: 9, minute: 0), zone: .utc))
    #expect(first.end == ICSDateTime(date: date("2026-12-10"), time: .init(hour: 9, minute: 30), zone: .utc))
    #expect(!first.isAllDay)
    #expect(first.recurrenceID == nil)
    #expect(!first.isRecurring)
  }

  @Test(
    "a start with a TZID keeps the zone name and the wall-clock time",
    .scenario("calendar-import", "A start with a time zone"))
  func aStartWithATimeZone() throws {
    let text = calendar(
      event("UID:u", "DTSTART;TZID=Europe/Berlin:20261210T140000", "DTEND;TZID=Europe/Berlin:20261210T150000"))

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.start.zone == .named("Europe/Berlin"))
    #expect(first.start.time == .init(hour: 14, minute: 0))
  }

  @Test("a start with no zone is floating", .scenario("calendar-import", "A floating start"))
  func aFloatingStart() throws {
    let first = try #require(ICSParser.parse(calendar(event("UID:u", "DTSTART:20261210T080000"))).first)

    #expect(first.start.zone == .floating)
  }

  @Test("a date-only start is an all-day event", .scenario("calendar-import", "An all-day event"))
  func anAllDayEvent() throws {
    let text = calendar(event("UID:u", "DTSTART;VALUE=DATE:20261224", "DTEND;VALUE=DATE:20261226", "SUMMARY:Holiday"))

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.isAllDay)
    #expect(first.start.date == date("2026-12-24"))
    #expect(first.start.time == nil)
    #expect(first.end?.date == date("2026-12-26"))
  }

  @Test("a duration stands in for an end", .scenario("calendar-import", "A duration"))
  func aDuration() throws {
    let text = calendar(event("UID:u", "DTSTART:20261210T090000Z", "DURATION:PT1H30M"))

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.end == nil)
    #expect(first.durationMinutes == 90)
  }

  @Test(
    "a duration is read in weeks, days, hours and minutes", .scenario("calendar-import", "Duration units"),
    arguments: [("P1D", 1440), ("P1W", 10080), ("PT45M", 45), ("P1DT2H", 1560), ("PT0S", 0)])
  func durationUnits(text: String, minutes: Int) throws {
    let source = calendar(event("UID:u", "DTSTART:20261210T090000Z", "DURATION:\(text)"))

    #expect(try #require(ICSParser.parse(source).first).durationMinutes == minutes)
  }

  @Test("long lines folded onto the next line are joined", .scenario("calendar-import", "Folded lines"))
  func foldedLines() throws {
    let text = calendar(event("UID:u", "DTSTART:20261210T090000Z", "SUMMARY:A very long", "  title that was folded"))

    #expect(try #require(ICSParser.parse(text).first).summary == "A very long title that was folded")
  }

  @Test(
    "escaped commas, semicolons, backslashes and newlines in text are unescaped",
    .scenario("calendar-import", "Escaped text"))
  func escapedText() throws {
    let text = calendar(event("UID:u", "DTSTART:20261210T090000Z", #"SUMMARY:Lunch\, then walk\; back\\home\nlater"#))

    #expect(try #require(ICSParser.parse(text).first).summary == "Lunch, then walk; back\\home\nlater")
  }

  @Test("a property is found whatever its case and parameters", .scenario("calendar-import", "Property names"))
  func propertyNamesAreCaseInsensitive() throws {
    let text = calendar(event("uid:u", "dtstart;tzid=UTC:20261210T090000", "summary:Hello"))

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.uid == "u")
    #expect(first.summary == "Hello")
    #expect(first.start.zone == .named("UTC"))
  }

  @Test(
    "an override of one occurrence of a recurring event carries its RECURRENCE-ID",
    .scenario("calendar-import", "An overridden occurrence"))
  func anOverriddenOccurrence() throws {
    let text = calendar(
      event(
        "UID:u", "RECURRENCE-ID:20261217T090000Z", "DTSTART:20261217T100000Z", "DTEND:20261217T110000Z",
        "SUMMARY:Moved"))

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.recurrenceID == "20261217T090000Z")
    #expect(!first.isRecurring)
  }

  @Test("an event with a repeat rule is marked recurring", .scenario("calendar-import", "A recurring event"))
  func aRecurringEvent() throws {
    let text = calendar(event("UID:u", "DTSTART:20261210T090000Z", "RRULE:FREQ=WEEKLY;BYDAY=TH"))

    #expect(try #require(ICSParser.parse(text).first).isRecurring)
  }

  @Test("a cancelled event is marked so", .scenario("calendar-import", "A cancelled event"))
  func aCancelledEvent() throws {
    let text = calendar(event("UID:u", "DTSTART:20261210T090000Z", "STATUS:CANCELLED"))

    #expect(try #require(ICSParser.parse(text).first).isCancelled)
  }

  @Test("events come back in the order of the file", .scenario("calendar-import", "Order"))
  func order() {
    let text = calendar(
      event("UID:b", "DTSTART:20261211T090000Z"), event("UID:a", "DTSTART:20261210T090000Z"))

    #expect(ICSParser.parse(text).map(\.uid) == ["b", "a"])
  }

  @Test("an event with no UID or no usable start is left out", .scenario("calendar-import", "Unusable events"))
  func unusableEventsAreLeftOut() {
    let text = calendar(
      event("DTSTART:20261210T090000Z"),
      event("UID:nostart"),
      event("UID:badstart", "DTSTART:not-a-date"),
      event("UID:badday", "DTSTART:20261340T090000Z"),
      event("UID:ok", "DTSTART:20261210T090000Z"))

    #expect(ICSParser.parse(text).map(\.uid) == ["ok"])
  }

  @Test(
    "things in a calendar that are not events are ignored, including an alarm inside an event",
    .scenario("calendar-import", "Other components"))
  func otherComponentsAreIgnored() throws {
    let text = calendar(
      "BEGIN:VTIMEZONE\r\nTZID:Europe/Berlin\r\nBEGIN:STANDARD\r\nDTSTART:19701025T030000\r\nEND:STANDARD\r\nEND:VTIMEZONE",
      "BEGIN:VTODO\r\nUID:todo\r\nDTSTART:20261210T090000Z\r\nEND:VTODO",
      event(
        "UID:u", "DTSTART:20261210T090000Z", "SUMMARY:Real", "BEGIN:VALARM", "SUMMARY:Alarm", "TRIGGER:-PT15M",
        "END:VALARM"))

    let events = ICSParser.parse(text)

    #expect(events.map(\.uid) == ["u"])
    #expect(events.first?.summary == "Real")
  }

  @Test(
    "bare line feeds work as line breaks, and a missing summary is empty",
    .scenario("calendar-import", "Bare line feeds"))
  func bareLineFeeds() throws {
    let text = "BEGIN:VCALENDAR\nBEGIN:VEVENT\nUID:u\nDTSTART:20261210T090000Z\nEND:VEVENT\nEND:VCALENDAR\n"

    let first = try #require(ICSParser.parse(text).first)

    #expect(first.summary == "")
  }

  @Test("text that is not a calendar gives no events", .scenario("calendar-import", "Not a calendar"))
  func notACalendar() {
    #expect(ICSParser.parse("").isEmpty)
    #expect(ICSParser.parse("just some words").isEmpty)
    #expect(ICSParser.parse("BEGIN:VEVENT\r\nUID:u\r\n").isEmpty)
  }
}

private func date(_ text: String) -> CalendarDate {
  guard let date = CalendarDate(isoString: text) else { preconditionFailure("not a date: \(text)") }
  return date
}
