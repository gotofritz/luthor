import Foundation
import LuthorDomain
import LuthorViewModels
import Testing

private func zone(_ name: String) -> TimeZone { TimeZone(identifier: name) ?? .gmt }

private func date(_ iso: String) -> CalendarDate { CalendarDate(isoString: iso) ?? CalendarDate(daysSinceEpoch: 0) }

private let december = date("2026-12-01")...date("2026-12-31")

private func convert(_ lines: [String], in zone: TimeZone = zone("Europe/Berlin")) -> ICSConversion {
  let text = (["BEGIN:VCALENDAR", "BEGIN:VEVENT", "UID:u1"] + lines + ["END:VEVENT", "END:VCALENDAR"])
    .joined(separator: "\r\n")
  return ICSDraftConverter(timeZone: zone).convert(ICSParser.parse(text), expandingIn: december)
}

@Suite("When the events of an .ics file are placed on the user's days")
struct ICSDraftConverterTests {
  @Test("a UTC time becomes the local day and minute", .scenario("calendar-import", "UTC becomes local"))
  func utcBecomesLocal() throws {
    let result = convert(["DTSTART:20261210T223000Z", "DTEND:20261210T233000Z", "SUMMARY:Late call"])

    let draft = try #require(result.drafts.first)
    #expect(draft.start == date("2026-12-10") && draft.startMinute == 23 * 60 + 30)
    #expect(draft.end == date("2026-12-11") && draft.endMinute == 30)
    #expect(draft.title == "Late call")
    #expect(draft.occurrence == nil)
  }

  @Test("a time in a named zone is moved to the user's zone", .scenario("calendar-import", "A named zone"))
  func namedZoneIsMoved() throws {
    let result = convert(
      ["DTSTART;TZID=America/New_York:20261210T090000", "DTEND;TZID=America/New_York:20261210T100000"],
      in: zone("Europe/Berlin"))

    let draft = try #require(result.drafts.first)
    #expect(draft.start == date("2026-12-10") && draft.startMinute == 15 * 60)
    #expect(draft.endMinute == 16 * 60)
    #expect(result.guessedZones == 0)
  }

  @Test("a floating time is kept as written", .scenario("calendar-import", "A floating time"))
  func floatingIsKept() throws {
    let result = convert(["DTSTART:20261210T090000", "DTEND:20261210T100000"])

    let draft = try #require(result.drafts.first)
    #expect(draft.startMinute == 9 * 60 && draft.endMinute == 10 * 60)
  }

  @Test(
    "a zone name the system does not know is read as floating and counted",
    .scenario("calendar-import", "An unknown zone"))
  func unknownZoneIsGuessed() throws {
    let result = convert(
      ["DTSTART;TZID=W. Europe Standard Time:20261210T090000", "DTEND;TZID=W. Europe Standard Time:20261210T100000"])

    let draft = try #require(result.drafts.first)
    #expect(draft.startMinute == 9 * 60)
    #expect(result.guessedZones == 1)
  }

  @Test("a DURATION gives the end when there is no DTEND", .scenario("calendar-import", "A duration gives the end"))
  func durationGivesEnd() throws {
    let result = convert(["DTSTART:20261210T090000", "DURATION:PT45M"])

    #expect(result.drafts.first?.endMinute == 9 * 60 + 45)
  }

  @Test("an end at midnight is the end of the day before", .scenario("calendar-import", "An end at midnight"))
  func endAtMidnight() throws {
    let result = convert(["DTSTART:20261210T220000", "DTEND:20261211T000000"])

    let draft = try #require(result.drafts.first)
    #expect(draft.end == date("2026-12-10") && draft.endMinute == 1440)
  }

  @Test(
    "an all-day event ends on the day before its exclusive DTEND",
    .scenario("calendar-import", "An exclusive all-day end"))
  func allDayEndIsExclusive() throws {
    let result = convert(["DTSTART;VALUE=DATE:20261210", "DTEND;VALUE=DATE:20261212"])

    let draft = try #require(result.drafts.first)
    #expect(draft.start == date("2026-12-10") && draft.end == date("2026-12-11"))
    #expect(draft.startMinute == nil && draft.endMinute == nil)
  }

  @Test("an all-day event with no end is one day", .scenario("calendar-import", "An all-day event with no end"))
  func allDayWithoutEnd() throws {
    let result = convert(["DTSTART;VALUE=DATE:20261210"])

    #expect(result.drafts.first?.end == date("2026-12-10"))
  }

  @Test("a cancelled event is left out", .scenario("calendar-import", "A cancelled event is left out"))
  func cancelledIsLeftOut() {
    let result = convert(["DTSTART:20261210T090000", "DTEND:20261210T100000", "STATUS:CANCELLED"])

    #expect(result.drafts.isEmpty)
  }

  @Test("a timed event with no end or duration is left out and counted", .scenario("calendar-import", "No length"))
  func noLengthIsSkipped() {
    let result = convert(["DTSTART:20261210T090000"])

    #expect(result.drafts.isEmpty)
    #expect(result.skipped == 1)
  }

  @Test(
    "an override of one occurrence keeps its RECURRENCE-ID as the occurrence",
    .scenario("calendar-import", "An override keeps its occurrence"))
  func overrideKeepsOccurrence() throws {
    let result = convert([
      "RECURRENCE-ID:20261210T090000", "DTSTART:20261210T100000", "DTEND:20261210T110000",
    ])

    #expect(result.drafts.first?.occurrence == "20261210T090000")
  }

  @Test(
    "a repeating event gives a draft for each occurrence, named by its start",
    .scenario("calendar-import", "A repeat is expanded"))
  func repeatingIsExpanded() {
    let result = convert([
      "DTSTART:20261210T090000", "DTEND:20261210T100000", "RRULE:FREQ=WEEKLY;COUNT=3",
    ])

    #expect(result.drafts.map(\.start) == [date("2026-12-10"), date("2026-12-17"), date("2026-12-24")])
    #expect(result.drafts.map(\.occurrence) == ["20261210T090000", "20261217T090000", "20261224T090000"])
    #expect(result.drafts.allSatisfy { $0.uid == "u1" && $0.startMinute == 9 * 60 })
    #expect(result.notExpanded == 0)
  }

  @Test(
    "each occurrence is placed in the user's zone on its own day", .scenario("calendar-import", "Following summer time")
  )
  func occurrencesFollowSummerTime() {
    // 09:00 in Berlin all year: 08:00 UTC in winter, 07:00 UTC in summer. Both give 09:00 for the user.
    let result = convert(
      [
        "DTSTART;TZID=Europe/Berlin:20261224T090000", "DTEND;TZID=Europe/Berlin:20261224T100000",
        "RRULE:FREQ=DAILY;COUNT=2",
      ],
      in: zone("America/New_York"))

    #expect(result.drafts.map(\.startMinute) == [3 * 60, 3 * 60])
  }

  @Test(
    "a repeating event whose rule is not understood gives its first occurrence and is counted",
    .scenario("calendar-import", "An unreadable repeat is counted"))
  func unreadableRuleIsCounted() {
    let result = convert(["DTSTART:20261210T090000", "DTEND:20261210T100000", "RRULE:FREQ=HOURLY"])

    #expect(result.drafts.count == 1)
    #expect(result.notExpanded == 1)
  }

  @Test(
    "a date taken out of a repeating event is not imported",
    .scenario("calendar-import", "An exception is not imported"))
  func exceptionIsNotImported() {
    let result = convert([
      "DTSTART:20261210T090000", "DTEND:20261210T100000", "RRULE:FREQ=WEEKLY;COUNT=3",
      "EXDATE:20261217T090000",
    ])

    #expect(result.drafts.map(\.start) == [date("2026-12-10"), date("2026-12-24")])
  }

  @Test("occurrences after the range are not made", .scenario("calendar-import", "The range ends the expansion"))
  func rangeEndsTheExpansion() {
    let result = convert(["DTSTART:20261228T090000", "DTEND:20261228T100000", "RRULE:FREQ=DAILY"])

    #expect(result.drafts.map(\.start).last == date("2026-12-31"))
  }

  @Test("a summer time change moves the local hour", .scenario("calendar-import", "Summer time moves the hour"))
  func summerTime() throws {
    let result = convert(["DTSTART:20260710T090000Z", "DTEND:20260710T100000Z"])

    #expect(result.drafts.first?.startMinute == 11 * 60)
  }
}
