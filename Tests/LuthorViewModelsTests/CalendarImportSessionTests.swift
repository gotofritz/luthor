import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = []) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { date("2026-12-09") }, timeZone: TimeZone(identifier: "Europe/Berlin") ?? .gmt)
  library.reload()
  return (library, log)
}

private func ics(_ events: [[String]]) -> String {
  let body = events.map { (["BEGIN:VEVENT"] + $0 + ["END:VEVENT"]).joined(separator: "\r\n") }
  return (["BEGIN:VCALENDAR", "VERSION:2.0"] + body + ["END:VCALENDAR"]).joined(separator: "\r\n") + "\r\n"
}

private let standup = [
  "UID:standup", "SUMMARY:Standup", "DTSTART:20261210T090000Z", "DTEND:20261210T093000Z",
]
private let offsite = ["UID:offsite", "SUMMARY:Offsite", "DTSTART;VALUE=DATE:20261214", "DTEND;VALUE=DATE:20261216"]
private let early = ["UID:early", "SUMMARY:Early", "DTSTART:20261210T060000Z", "DTEND:20261210T063000Z"]
private let farAway = ["UID:far", "SUMMARY:Next year", "DTSTART:20270910T090000Z", "DTEND:20270910T100000Z"]
private let past = ["UID:past", "SUMMARY:Last week", "DTSTART:20261201T090000Z", "DTEND:20261201T100000Z"]

@MainActor
@Suite("When an .ics file is imported")
struct CalendarImportSessionTests {
  @Test(
    "the range starts today and ends at the last day the file holds, within the furthest day allowed",
    .scenario("calendar-import", "The default range"))
  func defaultRange() throws {
    let (library, _) = makeLibrary()

    let session = try #require(library.beginCalendarImport(text: ics([past, standup, offsite, farAway]), name: "Work"))

    #expect(session.sourceRange == date("2026-12-01")...date("2027-09-10"))
    #expect(session.firstDay == date("2026-12-09"))
    #expect(session.lastDay == date("2027-06-09"))
  }

  @Test("the furthest day follows the setting", .scenario("calendar-import", "The furthest day follows the setting"))
  func furthestDayFollowsSetting() throws {
    let (library, _) = makeLibrary([settingChanged(.maxCalendarFutureMonths, to: "12", lamport: 1)])

    let session = try #require(library.beginCalendarImport(text: ics([standup, farAway]), name: "Work"))

    #expect(session.latestDay == date("2027-12-09"))
    #expect(session.lastDay == date("2027-09-10"))
  }

  @Test(
    "a day chosen beyond the furthest day, or before the file's first, is held to them",
    .scenario("calendar-import", "Chosen days are clamped"))
  func chosenDaysAreClamped() throws {
    let (library, _) = makeLibrary()
    let session = try #require(library.beginCalendarImport(text: ics([past, standup, farAway]), name: "Work"))

    session.lastDay = date("2030-01-01")
    session.firstDay = date("2020-01-01")

    #expect(session.lastDay == date("2027-06-09"))
    #expect(session.firstDay == date("2026-12-01"))
  }

  @Test(
    "importing writes the events of the range, in the user's time zone, on the current context",
    .scenario("calendar-import", "Importing writes events"))
  func importingWritesEvents() throws {
    let (library, _) = makeLibrary()
    let session = try #require(library.beginCalendarImport(text: ics([past, standup, offsite, farAway]), name: "Work"))

    session.importEvents()

    let day = library.importedEvents(on: date("2026-12-10"))
    #expect(day.map(\.title) == ["Standup"])
    #expect(day.first?.startMinute == 10 * 60)
    #expect(library.importedEvents(on: date("2026-12-15")).map(\.title) == ["Offsite"])
    #expect(library.importedEvents(on: date("2026-12-01")).isEmpty)
    #expect(library.importedEvents(on: date("2027-09-10")).isEmpty)
    #expect(session.result == .imported(count: 2, missing: []))
  }

  @Test("importing the same file again writes nothing", .scenario("calendar-import", "Importing twice"))
  func importingTwiceWritesNothing() throws {
    let (library, log) = makeLibrary()
    try #require(library.beginCalendarImport(text: ics([standup]), name: "Work")).importEvents()
    let written = log.events.count

    try #require(library.beginCalendarImport(text: ics([standup]), name: "Work")).importEvents()

    #expect(log.events.count == written)
  }

  @Test(
    "an event the file no longer has is offered for removal, and stays until it is confirmed",
    .scenario("calendar-import", "Missing events are offered"))
  func missingEventsAreOffered() throws {
    let (library, _) = makeLibrary()
    try #require(library.beginCalendarImport(text: ics([standup, offsite]), name: "Work")).importEvents()

    let session = try #require(library.beginCalendarImport(text: ics([early, offsite]), name: "Work"))
    session.importEvents()

    guard case .imported(_, let missing) = session.result else {
      Issue.record("not imported")
      return
    }
    #expect(missing.map(\.title) == ["Standup"])
    #expect(library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Early", "Standup"])

    session.removeMissing(missing.map(\.key))

    #expect(library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Early"])
    #expect(library.importedEvents(on: date("2026-12-15")).map(\.title) == ["Offsite"])
  }

  @Test(
    "events of a day outside the range chosen are not offered for removal",
    .scenario("calendar-import", "Only inside the range"))
  func missingStaysInsideRange() throws {
    let (library, _) = makeLibrary()
    try #require(library.beginCalendarImport(text: ics([standup, offsite]), name: "Work")).importEvents()

    let session = try #require(library.beginCalendarImport(text: ics([offsite]), name: "Work"))
    session.firstDay = date("2026-12-11")
    session.importEvents()

    #expect(session.result == .imported(count: 0, missing: []))
  }

  @Test("what could not be read properly is counted", .scenario("calendar-import", "Counting what was guessed"))
  func countsWhatWasGuessed() throws {
    let (library, _) = makeLibrary()
    let odd = ["UID:odd", "DTSTART;TZID=Nowhere/Land:20261210T090000", "DTEND;TZID=Nowhere/Land:20261210T100000"]
    let repeating = ["UID:rep", "DTSTART:20261211T090000Z", "DTEND:20261211T100000Z", "RRULE:FREQ=SECONDLY"]

    let session = try #require(library.beginCalendarImport(text: ics([odd, repeating]), name: "Work"))

    #expect(session.guessedZones == 1)
    #expect(session.notExpanded == 1)
  }

  @Test(
    "a repeating event is imported on every day its rule gives, up to the last day chosen",
    .scenario("calendar-import", "A repeat fills the range"))
  func repeatingEventFillsTheRange() throws {
    let (library, _) = makeLibrary()
    let weekly = standup + ["RRULE:FREQ=WEEKLY"]

    let session = try #require(library.beginCalendarImport(text: ics([weekly]), name: "Work"))
    session.lastDay = date("2026-12-31")
    session.importEvents()

    #expect(session.result == .imported(count: 4, missing: []))
    #expect(library.importedEvents(on: date("2026-12-17")).map(\.title) == ["Standup"])
    #expect(library.importedEvents(on: date("2026-12-24")).map(\.title) == ["Standup"])
    #expect(library.importedEvents(on: date("2026-12-18")).isEmpty)
    #expect(session.notExpanded == 0)
  }

  @Test(
    "an endless repeating event makes the range reach the furthest day allowed",
    .scenario("calendar-import", "An endless repeat"))
  func endlessEventReachesFurthestDay() throws {
    let (library, _) = makeLibrary()

    let session = try #require(library.beginCalendarImport(text: ics([standup + ["RRULE:FREQ=DAILY"]]), name: "Work"))

    #expect(session.sourceRange.upperBound == date("2027-06-09"))
    #expect(session.lastDay == date("2027-06-09"))
  }

  @Test(
    "a date taken out of a repeating event since the last import is offered for removal",
    .scenario("calendar-import", "A removed occurrence"))
  func removedOccurrenceIsOffered() throws {
    let (library, _) = makeLibrary()
    let weekly = standup + ["RRULE:FREQ=WEEKLY;COUNT=3"]
    let first = try #require(library.beginCalendarImport(text: ics([weekly]), name: "Work"))
    first.importEvents()

    let second = try #require(
      library.beginCalendarImport(text: ics([weekly + ["EXDATE:20261217T090000Z"]]), name: "Work"))
    second.importEvents()

    guard case .imported(let count, let missing)? = second.result else {
      Issue.record("not imported")
      return
    }
    #expect(count == 0)
    #expect(missing.map(\.start) == [date("2026-12-17")])
  }

  @Test(
    "an override changes its occurrence in place instead of adding another event",
    .scenario("calendar-import", "An override in place"))
  func overrideUpdatesTheOccurrence() throws {
    let (library, _) = makeLibrary()
    let weekly = standup + ["RRULE:FREQ=WEEKLY;COUNT=3"]
    try #require(library.beginCalendarImport(text: ics([weekly]), name: "Work")).importEvents()
    let moved = [
      "UID:standup", "SUMMARY:Standup (late)", "RECURRENCE-ID:20261217T090000Z", "DTSTART:20261217T140000Z",
      "DTEND:20261217T143000Z",
    ]

    let session = try #require(library.beginCalendarImport(text: ics([weekly, moved]), name: "Work"))
    session.importEvents()

    #expect(session.result == .imported(count: 1, missing: []))
    #expect(library.importedEvents(on: date("2026-12-17")).map(\.title) == ["Standup (late)"])
  }

  @Test("a file with no event in it begins nothing", .scenario("calendar-import", "An empty file"))
  func emptyFileBeginsNothing() {
    let (library, _) = makeLibrary()

    #expect(library.beginCalendarImport(text: "not a calendar", name: "Work") == nil)
    #expect(library.errorMessage == "No events were found in that file.")
  }

  @Test(
    "the day shown lists the imported events, timed ones laid out and whole-day ones apart",
    .scenario("calendar-import", "The day lists events"))
  func theDayShownListsEvents() throws {
    let (library, _) = makeLibrary()
    try #require(library.beginCalendarImport(text: ics([standup, offsite]), name: "Work")).importEvents()

    library.show(.today)
    library.showDay(date("2026-12-10"))
    #expect(library.planEvents.map(\.title) == ["Standup"])
    #expect(library.planEvents.map(\.start) == [10 * 60])
    #expect(library.planAllDayEvents.isEmpty)

    library.showDay(date("2026-12-15"))
    #expect(library.planEvents.isEmpty)
    #expect(library.planAllDayEvents.map(\.title) == ["Offsite"])
  }

  @Test(
    "a span drawn over an event is not free, so no task is begun there",
    .scenario("calendar-import", "Drawing over an event"))
  func drawingOverAnEventIsRefused() throws {
    let (library, _) = makeLibrary()
    try #require(library.beginCalendarImport(text: ics([standup]), name: "Work")).importEvents()
    library.show(.today)
    library.showDay(date("2026-12-10"))

    #expect(library.drawnSpan(between: 10 * 60 + 5, and: 10 * 60 + 20)?.isFree == false)
    #expect(library.drawnSpan(between: 12 * 60, and: 12 * 60 + 30)?.isFree == true)
  }

  @Test(
    "the furthest day of an import is set from the library", .scenario("calendar-import", "Setting the furthest day"))
  func settingTheFurthestDay() {
    let (library, _) = makeLibrary()

    library.changeGlobalMaxCalendarFutureMonths(9)

    #expect(library.globalSettings.maxCalendarFutureMonths == 9)
  }
}
