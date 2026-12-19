import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on. Times in the files are floating, so they are read the
// same in any time zone.

private func calendarFile(_ events: [[String]]) -> String {
  let body = events.map { (["BEGIN:VEVENT"] + $0 + ["END:VEVENT"]).joined(separator: "\r\n") }
  return (["BEGIN:VCALENDAR", "VERSION:2.0"] + body + ["END:VCALENDAR"]).joined(separator: "\r\n") + "\r\n"
}

private let standup = ["UID:standup", "SUMMARY:Team standup", "DTSTART:20261020T100000", "DTEND:20261020T110000"]
private let offsite = [
  "UID:offsite", "SUMMARY:Offsite", "DTSTART;VALUE=DATE:20261022", "DTEND;VALUE=DATE:20261023",
]
private let review = ["UID:review", "SUMMARY:Design review", "DTSTART:20261021T140000", "DTEND:20261021T150000"]

@MainActor
@Suite("Given an .ics file picked from File > Import Calendar…")
struct CalendarImportFlowTests {
  @Test(
    "its events appear on the days they fall on, and a task planned for the day goes round them",
    .scenario("calendar-import", "Events on their days"))
  func eventsAppearOnTheirDays() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 90m")
    library.show(.today)
    let report = try library.task("write report")
    library.schedule(report, on: date("2026-10-20"))

    let session = try #require(library.beginCalendarImport(text: calendarFile([standup, offsite]), name: "Work"))
    session.importEvents()
    library.showDay(date("2026-10-20"))

    #expect(library.planEvents.map(\.title) == ["Team standup"])
    #expect(library.planEvents.map(\.start) == [10 * 60])
    #expect(library.planSlots.map(\.start) == [11 * 60])
    library.showDay(date("2026-10-22"))
    #expect(library.planAllDayEvents.map(\.title) == ["Offsite"])
  }

  @Test(
    "a repeating event shows on each of its days, less the one taken out, and the one moved shows where it went",
    .scenario("calendar-import", "A repeat in the window"))
  func repeatingEventShowsOnEachDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let weekly = standup + ["RRULE:FREQ=WEEKLY;COUNT=4", "EXDATE:20261027T100000"]
    let moved = [
      "UID:standup", "SUMMARY:Team standup (late)", "RECURRENCE-ID:20261103T100000", "DTSTART:20261103T150000",
      "DTEND:20261103T160000",
    ]

    let session = try #require(library.beginCalendarImport(text: calendarFile([weekly, moved]), name: "Work"))
    session.importEvents()
    library.show(.today)

    for (day, expected) in [
      ("2026-10-20", ["Team standup"]), ("2026-10-27", []), ("2026-11-03", ["Team standup (late)"]),
      ("2026-11-10", ["Team standup"]), ("2026-11-17", []),
    ] {
      library.showDay(date(day))
      #expect(library.planEvents.map(\.title) == expected, "on \(day)")
    }
    library.showDay(date("2026-11-03"))
    #expect(library.planEvents.map(\.start) == [15 * 60])
  }

  @Test("the days are chosen, and nothing outside them is imported", .scenario("calendar-import", "Chosen days only"))
  func onlyTheChosenDaysAreImported() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))

    let session = try #require(
      library.beginCalendarImport(text: calendarFile([standup, review, offsite]), name: "Work"))
    session.firstDay = date("2026-10-21")
    session.lastDay = date("2026-10-21")
    session.importEvents()
    library.show(.today)

    library.showDay(date("2026-10-20"))
    #expect(library.planEvents.isEmpty)
    library.showDay(date("2026-10-21"))
    #expect(library.planEvents.map(\.title) == ["Design review"])
  }

  @Test(
    "importing the file again after the source dropped an event offers to remove it, and a relaunch keeps the rest",
    .scenario("calendar-import", "Removal is offered again"))
  func removalIsOffered() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    try #require(library.beginCalendarImport(text: calendarFile([standup, review]), name: "Work")).importEvents()

    let again = try #require(library.beginCalendarImport(text: calendarFile([standup, offsite]), name: "Work"))
    again.importEvents()
    guard case .imported(_, let missing) = again.result else {
      Issue.record("the import did not run")
      return
    }
    #expect(missing.map(\.title) == ["Design review"])
    #expect(!library.importedEvents(on: date("2026-10-21")).isEmpty)
    again.removeMissing(missing.map(\.key))

    let relaunched = launchApp(on: url)
    #expect(relaunched.importedEvents(on: date("2026-10-21")).isEmpty)
    #expect(relaunched.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
  }
}
