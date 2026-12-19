import LuthorDomain
import Testing

private func date(_ iso: String) -> CalendarDate { CalendarDate(isoString: iso) ?? CalendarDate(daysSinceEpoch: 0) }

private func file(_ events: [[String]]) -> String {
  let body = events.flatMap { ["BEGIN:VEVENT"] + $0 + ["END:VEVENT"] }
  return (["BEGIN:VCALENDAR", "VERSION:2.0"] + body + ["END:VCALENDAR"]).joined(separator: "\r\n") + "\r\n"
}

private let anHour = ["DTSTART:20261210T090000", "DTEND:20261210T100000"]  // a Thursday

/// The days the occurrences of the first event fall on, as `2026-12-10`.
private func days(
  _ rule: String, start: [String] = anHour, from: String = "2026-12-01", through: String = "2030-12-31"
) -> [String] {
  let events = ICSParser.parse(file([["UID:u"] + start + ["RRULE:\(rule)"]]))
  let result = ICSRecurrence.expand(events, in: date(from)...date(through))
  return result.events.map(\.start.date.isoString)
}

@Suite("When the rule of a repeating event is read")
struct ICSRecurrenceRuleTests {
  @Test(
    "the parser keeps the rule, the dates taken out and the RECURRENCE-ID as a date",
    .scenario("calendar-import", "The parts of a repeat"))
  func parserKeepsTheParts() throws {
    let text = file([
      [
        "UID:u", "DTSTART;TZID=Europe/Berlin:20261210T090000", "RRULE:FREQ=WEEKLY",
        "EXDATE;TZID=Europe/Berlin:20261217T090000,20261224T090000", "EXDATE;TZID=Europe/Berlin:20261231T090000",
      ],
      ["UID:u", "RECURRENCE-ID;TZID=Europe/Berlin:20261203T090000", "DTSTART;TZID=Europe/Berlin:20261203T100000"],
    ])

    let events = ICSParser.parse(text)

    #expect(events[0].recurrence != nil)
    #expect(events[0].exceptions.map(\.date.isoString) == ["2026-12-17", "2026-12-24", "2026-12-31"])
    #expect(events[0].exceptions.first?.zone == .named("Europe/Berlin"))
    #expect(events[1].recurrenceDate?.date == date("2026-12-03"))
    #expect(events[1].recurrence == nil)
  }

  @Test(
    "a rule that is not understood is marked recurring but has no rule",
    .scenario("calendar-import", "An unreadable rule"))
  func unreadableRule() throws {
    let text = file([["UID:u", "DTSTART:20261210T090000", "RRULE:FREQ=HOURLY;INTERVAL=2"]])

    let event = try #require(ICSParser.parse(text).first)

    #expect(event.isRecurring)
    #expect(event.recurrence == nil)
  }
}

@Suite("When a repeating event is expanded")
struct ICSRecurrenceTests {
  @Test(
    "the days of a rule", .scenario("calendar-import", "Simple rules"),
    arguments: [
      ("FREQ=DAILY;COUNT=3", ["2026-12-10", "2026-12-11", "2026-12-12"]),
      ("FREQ=DAILY;INTERVAL=3;COUNT=3", ["2026-12-10", "2026-12-13", "2026-12-16"]),
      ("FREQ=WEEKLY;COUNT=3", ["2026-12-10", "2026-12-17", "2026-12-24"]),
      ("FREQ=WEEKLY;INTERVAL=2;COUNT=3", ["2026-12-10", "2026-12-24", "2027-01-07"]),
      (
        "FREQ=WEEKLY;BYDAY=MO,WE,FR;COUNT=4",
        ["2026-12-10", "2026-12-11", "2026-12-14", "2026-12-16"]
      ),
      ("FREQ=WEEKLY;BYDAY=TH;UNTIL=20261224", ["2026-12-10", "2026-12-17", "2026-12-24"]),
      ("FREQ=WEEKLY;BYDAY=TH;UNTIL=20261224T080000Z", ["2026-12-10", "2026-12-17", "2026-12-24"]),
      ("FREQ=MONTHLY;COUNT=3", ["2026-12-10", "2027-01-10", "2027-02-10"]),
      ("FREQ=MONTHLY;INTERVAL=2;COUNT=3", ["2026-12-10", "2027-02-10", "2027-04-10"]),
      ("FREQ=MONTHLY;BYMONTHDAY=1,15;COUNT=4", ["2026-12-15", "2027-01-01", "2027-01-15", "2026-12-10"]),
      ("FREQ=YEARLY;COUNT=3", ["2026-12-10", "2027-12-10", "2028-12-10"]),
    ]
  )
  func simpleRules(rule: String, expected: [String]) {
    // A rule whose days do not include the start still has the start as its first occurrence.
    #expect(days(rule).sorted() == expected.sorted())
  }

  @Test(
    "a monthly or yearly rule that picks days in the month", .scenario("calendar-import", "Monthly rules"),
    arguments: [
      ("FREQ=MONTHLY;BYMONTHDAY=-1;COUNT=3", ["2026-12-10", "2026-12-31", "2027-01-31"]),
      ("FREQ=MONTHLY;BYDAY=2TU;COUNT=3", ["2026-12-10", "2027-01-12", "2027-02-09"]),
      ("FREQ=MONTHLY;BYDAY=-1FR;COUNT=3", ["2026-12-10", "2026-12-25", "2027-01-29"]),
      (
        "FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1;COUNT=3",
        ["2026-12-10", "2026-12-31", "2027-01-29"]
      ),
      ("FREQ=MONTHLY;BYDAY=FR;BYSETPOS=1;COUNT=3", ["2026-12-10", "2027-01-01", "2027-02-05"]),
      ("FREQ=YEARLY;BYMONTH=3;BYDAY=2SU;COUNT=3", ["2026-12-10", "2027-03-14", "2028-03-12"]),
      ("FREQ=YEARLY;BYMONTH=1,7;BYMONTHDAY=4;COUNT=4", ["2026-12-10", "2027-01-04", "2027-07-04", "2028-01-04"]),
    ]
  )
  func monthlyRules(rule: String, expected: [String]) {
    // The start is always the first occurrence; it is among the days when the rule matches it.
    let result = days(rule, from: "2026-12-01")
    #expect(Set(result) == Set(expected))
    #expect(result == result.sorted())
  }

  @Test("a monthly rule on the 31st skips the months with fewer days", .scenario("calendar-import", "The 31st"))
  func monthlyOnThe31st() {
    let result = days(
      "FREQ=MONTHLY;COUNT=4", start: ["DTSTART:20261031T090000", "DTEND:20261031T100000"], from: "2026-10-01")

    #expect(result == ["2026-10-31", "2026-12-31", "2027-01-31", "2027-03-31"])
  }

  @Test("a yearly rule on 29 February falls in leap years only", .scenario("calendar-import", "Leap day"))
  func leapDay() {
    let result = days(
      "FREQ=YEARLY;COUNT=3", start: ["DTSTART:20240229T090000", "DTEND:20240229T100000"], from: "2024-01-01",
      through: "2040-12-31")

    #expect(result == ["2024-02-29", "2028-02-29", "2032-02-29"])
  }

  @Test("the week starts on the day WKST names", .scenario("calendar-import", "The week start"))
  func weekStart() {
    // 2026-12-13 is a Sunday. With weeks starting on Monday, every second week skips from Sunday to the Monday
    // after the next; with weeks starting on Sunday, the Sunday opens the week of the Monday after it.
    let start = ["DTSTART:20261213T090000", "DTEND:20261213T100000"]
    let monday = days("FREQ=WEEKLY;INTERVAL=2;BYDAY=SU,MO;WKST=MO;COUNT=4", start: start, from: "2026-12-01")
    let sunday = days("FREQ=WEEKLY;INTERVAL=2;BYDAY=SU,MO;WKST=SU;COUNT=4", start: start, from: "2026-12-01")

    #expect(monday == ["2026-12-13", "2026-12-21", "2026-12-27", "2027-01-04"])
    #expect(sunday == ["2026-12-13", "2026-12-14", "2026-12-27", "2026-12-28"])
  }

  @Test("an endless rule stops at the end of the range", .scenario("calendar-import", "Stops at the range"))
  func stopsAtRange() {
    let result = days("FREQ=DAILY", through: "2026-12-14")

    #expect(result == ["2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13", "2026-12-14"])
  }

  @Test(
    "occurrences before the range are left out, but still count towards COUNT",
    .scenario("calendar-import", "Before the range"))
  func beforeRangeIsLeftOut() {
    let result = days("FREQ=DAILY;COUNT=5", from: "2026-12-12")

    #expect(result == ["2026-12-12", "2026-12-13", "2026-12-14"])
  }

  @Test(
    "each occurrence keeps the time and the length of the first", .scenario("calendar-import", "Time and length kept"))
  func keepsTimeAndLength() throws {
    let events = ICSParser.parse(file([["UID:u"] + anHour + ["RRULE:FREQ=DAILY;COUNT=2"]]))

    let second = try #require(ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31")).events.last)

    #expect(second.start.date == date("2026-12-11") && second.start.time == .init(hour: 9, minute: 0))
    #expect(second.end?.date == date("2026-12-11") && second.end?.time == .init(hour: 10, minute: 0))
    #expect(!second.isRecurring)
  }

  @Test(
    "an event that runs past midnight still ends the same distance after its start",
    .scenario("calendar-import", "Past midnight"))
  func keepsDaysSpanned() throws {
    let events = ICSParser.parse(
      file([["UID:u", "DTSTART:20261210T220000", "DTEND:20261211T020000", "RRULE:FREQ=WEEKLY;COUNT=2"]]))

    let second = try #require(ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31")).events.last)

    #expect(second.start.date == date("2026-12-17"))
    #expect(second.end?.date == date("2026-12-18") && second.end?.time == .init(hour: 2, minute: 0))
  }

  @Test(
    "an all-day event repeats as whole days, with the end after its last day",
    .scenario("calendar-import", "Repeating all-day"))
  func allDay() throws {
    let events = ICSParser.parse(
      file([
        ["UID:u", "DTSTART;VALUE=DATE:20261210", "DTEND;VALUE=DATE:20261212", "RRULE:FREQ=WEEKLY;COUNT=2"]
      ]))

    let second = try #require(ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31")).events.last)

    #expect(second.isAllDay)
    #expect(second.start.date == date("2026-12-17") && second.end?.date == date("2026-12-19"))
  }

  @Test("a duration is kept", .scenario("calendar-import", "A duration is kept"))
  func durationKept() throws {
    let events = ICSParser.parse(
      file([["UID:u", "DTSTART:20261210T090000", "DURATION:PT45M", "RRULE:FREQ=DAILY;COUNT=2"]]))

    let second = try #require(ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31")).events.last)

    #expect(second.durationMinutes == 45)
  }

  @Test(
    "an occurrence is named by its start as the file would write it",
    .scenario("calendar-import", "The occurrence name"))
  func occurrenceKey() {
    let utc = ICSParser.parse(file([["UID:u", "DTSTART:20261210T090000Z", "RRULE:FREQ=DAILY;COUNT=2"]]))
    let zoned = ICSParser.parse(
      file([["UID:u", "DTSTART;TZID=Europe/Berlin:20261210T090000", "RRULE:FREQ=DAILY;COUNT=2"]]))
    let whole = ICSParser.parse(
      file([["UID:u", "DTSTART;VALUE=DATE:20261210", "RRULE:FREQ=DAILY;COUNT=2"]]))
    let range = date("2026-12-01")...date("2026-12-31")

    #expect(
      ICSRecurrence.expand(utc, in: range).events.map(\.recurrenceID) == ["20261210T090000Z", "20261211T090000Z"])
    #expect(
      ICSRecurrence.expand(zoned, in: range).events.map(\.recurrenceID) == ["20261210T090000", "20261211T090000"])
    #expect(ICSRecurrence.expand(whole, in: range).events.map(\.recurrenceID) == ["20261210", "20261211"])
  }

  @Test("an event that does not repeat comes through as it is", .scenario("calendar-import", "A plain event"))
  func plainEventUntouched() {
    let events = ICSParser.parse(file([["UID:u"] + anHour]))

    let result = ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31"))

    #expect(result.events == events)
    #expect(result.expanded == 0 && result.unexpanded == 0)
  }

  @Test(
    "a rule that is not understood leaves the one event and is counted",
    .scenario("calendar-import", "An unreadable rule stays"))
  func unreadableRuleStays() {
    let events = ICSParser.parse(file([["UID:u"] + anHour + ["RRULE:FREQ=HOURLY"]]))

    let result = ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31"))

    #expect(result.events == events)
    #expect(result.unexpanded == 1 && result.expanded == 0)
  }

  @Test("the repeating events expanded are counted", .scenario("calendar-import", "Expanded events are counted"))
  func expandedCounted() {
    let events = ICSParser.parse(file([["UID:u"] + anHour + ["RRULE:FREQ=DAILY;COUNT=2"]]))

    #expect(ICSRecurrence.expand(events, in: date("2026-12-01")...date("2026-12-31")).expanded == 1)
  }
}

@Suite("When a repeating event has exceptions and overrides")
struct ICSRecurrenceExceptionTests {
  private func expand(_ events: [[String]], through: String = "2026-12-31") -> [ICSEvent] {
    ICSRecurrence.expand(ICSParser.parse(file(events)), in: date("2026-12-01")...date(through)).events
  }

  private let weekly = [
    "UID:u", "DTSTART:20261210T090000", "DTEND:20261210T100000", "RRULE:FREQ=WEEKLY", "SUMMARY:Sync",
  ]

  @Test("a date in EXDATE is not an occurrence", .scenario("calendar-import", "A date taken out"))
  func exdateRemoves() {
    let events = expand([weekly + ["EXDATE:20261217T090000"]])

    #expect(events.map(\.start.date.isoString) == ["2026-12-10", "2026-12-24", "2026-12-31"])
  }

  @Test(
    "several dates in one EXDATE, and several EXDATE lines, all remove",
    .scenario("calendar-import", "Several dates taken out"))
  func severalExdates() {
    let events = expand([weekly + ["EXDATE:20261217T090000,20261224T090000", "EXDATE:20261231T090000"]])

    #expect(events.map(\.start.date.isoString) == ["2026-12-10"])
  }

  @Test(
    "an EXDATE of a whole day removes the occurrence of an all-day event",
    .scenario("calendar-import", "A day taken out"))
  func exdateOfADay() {
    let events = expand([
      [
        "UID:u", "DTSTART;VALUE=DATE:20261210", "RRULE:FREQ=WEEKLY;COUNT=3", "EXDATE;VALUE=DATE:20261217",
      ]
    ])

    #expect(events.map(\.start.date.isoString) == ["2026-12-10", "2026-12-24"])
  }

  @Test(
    "an override replaces its occurrence, under the same occurrence name",
    .scenario("calendar-import", "An override replaces"))
  func overrideReplaces() throws {
    let events = expand([
      weekly,
      [
        "UID:u", "RECURRENCE-ID:20261217T090000", "DTSTART:20261217T140000", "DTEND:20261217T150000",
        "SUMMARY:Sync (moved)",
      ],
    ])

    #expect(events.map(\.summary) == ["Sync", "Sync (moved)", "Sync", "Sync"])
    let moved = try #require(events.first { $0.summary == "Sync (moved)" })
    #expect(moved.start.time == .init(hour: 14, minute: 0))
    #expect(moved.recurrenceID == "20261217T090000")
  }

  @Test("a cancelled override takes its occurrence off", .scenario("calendar-import", "A cancelled override"))
  func cancelledOverride() {
    let events = expand([
      weekly,
      ["UID:u", "RECURRENCE-ID:20261217T090000", "DTSTART:20261217T090000", "STATUS:CANCELLED"],
    ])

    #expect(
      events.filter { !$0.isCancelled }.map(\.start.date.isoString) == ["2026-12-10", "2026-12-24", "2026-12-31"])
  }

  @Test(
    "an override of another event with the same UID elsewhere does not touch this one",
    .scenario("calendar-import", "Another event's override"))
  func overrideNeedsTheSameUID() {
    let events = expand([
      weekly,
      ["UID:other", "RECURRENCE-ID:20261217T090000", "DTSTART:20261217T140000", "DTEND:20261217T150000"],
    ])

    #expect(events.count == 4 + 1)
  }

  @Test(
    "an override whose occurrence the rule does not give stays as an event of its own",
    .scenario("calendar-import", "An orphan override"))
  func orphanOverrideStays() {
    let events = expand([
      weekly,
      [
        "UID:u", "RECURRENCE-ID:20261218T090000", "DTSTART:20261218T140000", "DTEND:20261218T150000",
        "SUMMARY:Extra",
      ],
    ])

    #expect(events.count == 5)
    #expect(events.contains { $0.summary == "Extra" && $0.recurrenceID == "20261218T090000" })
  }

  @Test(
    "an override in UTC finds its occurrence written in a named zone",
    .scenario("calendar-import", "An override in another zone"))
  func overrideZoneDiffers() {
    let events = expand([
      ["UID:u", "DTSTART;TZID=Europe/Berlin:20261210T090000", "DTEND;TZID=Europe/Berlin:20261210T100000"]
        + ["RRULE:FREQ=WEEKLY;COUNT=2", "SUMMARY:Sync"],
      [
        "UID:u", "RECURRENCE-ID:20261217T080000Z", "DTSTART:20261217T130000Z", "DTEND:20261217T140000Z",
        "SUMMARY:Moved",
      ],
    ])

    #expect(events.map(\.summary) == ["Sync", "Moved"])
  }
}
