import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on.

private func calendarFile(_ events: [[String]]) -> String {
  let body = events.map { (["BEGIN:VEVENT"] + $0 + ["END:VEVENT"]).joined(separator: "\r\n") }
  return (["BEGIN:VCALENDAR", "VERSION:2.0"] + body + ["END:VCALENDAR"]).joined(separator: "\r\n") + "\r\n"
}

private let standup = ["UID:standup", "SUMMARY:Team standup", "DTSTART:20261020T100000", "DTEND:20261020T110000"]
private let standupKey = ImportedEventKey(calendarID: "Work", uid: "standup", occurrence: nil)

@MainActor
@Suite("Given an imported event that is part of the schedule")
struct CalendarMatchFlowTests {
  @Test(
    "it is matched to a task, which it keeps after a re-import and a relaunch, until it is unmatched",
    .scenario("calendar-matching", "Match, keep, unmatch"))
  func matchKeepUnmatch() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("prepare slides !a 30m")
    library.show(.today)
    let slides = try library.task("prepare slides")
    try #require(library.beginCalendarImport(text: calendarFile([standup]), name: "Work")).importEvents()
    library.showDay(date("2026-10-20"))
    #expect(library.matchedTask(of: standupKey) == nil)

    #expect(library.matchCandidates(matching: "slides").map(\.id) == [slides])
    library.matchEvent(standupKey, to: slides)
    #expect(library.matchedTask(of: standupKey)?.title == "prepare slides")
    #expect(library.planEvents.map(\.title) == ["Team standup"])

    try #require(library.beginCalendarImport(text: calendarFile([standup]), name: "Work")).importEvents()
    #expect(library.matchedTask(of: standupKey)?.id == slides)
    let relaunched = launchApp(on: url)
    #expect(relaunched.matchedTask(of: standupKey)?.id == slides)

    relaunched.unmatchEvent(standupKey)
    #expect(relaunched.matchedTask(of: standupKey) == nil)
    #expect(launchApp(on: url).matchedTask(of: standupKey) == nil)
  }

  @Test("matching never creates a task", .scenario("calendar-matching", "No task created"))
  func matchingCreatesNoTask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("prepare slides")
    try #require(library.beginCalendarImport(text: calendarFile([standup]), name: "Work")).importEvents()
    let before = library.matchCandidates(matching: "").count

    library.matchEvent(standupKey, to: try library.task("prepare slides"))

    #expect(library.matchCandidates(matching: "").count == before)
  }
}
