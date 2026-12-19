import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A subscribed calendar: a name, a secret address and the context it feeds, kept on this Mac. Monday 2026-10-19
// is the day the window is launched on.

private func calendarFile(_ events: [[String]]) -> String {
  let body = events.map { (["BEGIN:VEVENT"] + $0 + ["END:VEVENT"]).joined(separator: "\r\n") }
  return (["BEGIN:VCALENDAR", "VERSION:2.0"] + body + ["END:VCALENDAR"]).joined(separator: "\r\n") + "\r\n"
}

private let standup = ["UID:standup", "SUMMARY:Team standup", "DTSTART:20261020T100000", "DTEND:20261020T110000"]
private let review = ["UID:review", "SUMMARY:Design review", "DTSTART:20261021T140000", "DTEND:20261021T150000"]
private let offsite = [
  "UID:offsite", "SUMMARY:Offsite", "DTSTART;VALUE=DATE:20261022", "DTEND;VALUE=DATE:20261023",
]
private let secret = "https://calendar.example.com/ical/work%40example.com/private-4f9a8c/basic.ics"

/// What stays on this Mac between launches: the list of sources and the vault with their addresses.
@MainActor
private final class ThisMac {
  let vault = InMemoryCalendarURLVault()
  let fetcher = StubCalendarFetcher()
  var sources: [CalendarSource] = []

  func launch(on log: URL) -> LibraryViewModel {
    let library = LibraryViewModel(
      log: JSONLinesEventLog(fileURL: log),
      commands: Commands(deviceID: DeviceID("mac"), ids: UUIDGenerator()),
      today: { date("2026-10-19") }, calendarSources: sources, calendarURLs: vault, calendarFetcher: fetcher)
    library.onCalendarSourcesChanged = { [self] in sources = $0 }
    library.reload()
    return library
  }
}

@MainActor
@Suite("Given a calendar subscribed to by its secret address")
struct CalendarSourceFlowTests {
  @Test(
    "one Refresh brings its events onto their days, and the address never reaches the log",
    .scenario("calendar-sources", "A refresh brings events"))
  func refreshBringsEventsAndKeepsTheAddressOutOfTheLog() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let library = mac.launch(on: dir.file("events.jsonl"))
    let address = try #require(URL(string: secret))
    mac.fetcher.serve(calendarFile([standup, offsite]), at: address)

    #expect(library.addCalendarSource(name: "Work", address: secret, context: .default))
    let source = try #require(library.calendarSources.first)
    let session = try #require(await library.refreshCalendarSource(source.id))

    #expect(mac.fetcher.requests == [address])
    #expect(session.result == .imported(count: 2, missing: []))
    #expect(library.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
    #expect(library.importedEvents(on: date("2026-10-22")).map(\.title) == ["Offsite"])
    let written = try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8)
    #expect(!written.contains("private-4f9a8c"))
    #expect(!written.contains("example.com"))
  }

  @Test(
    "refreshing again after the source dropped an event updates the rest and offers to remove it",
    .scenario("calendar-sources", "A refresh offers removal"))
  func refreshOffersRemoval() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let library = mac.launch(on: dir.file("events.jsonl"))
    let address = try #require(URL(string: secret))
    mac.fetcher.serve(calendarFile([standup, review]), at: address)
    library.addCalendarSource(name: "Work", address: secret, context: .default)
    let source = try #require(library.calendarSources.first)
    _ = await library.refreshCalendarSource(source.id)

    mac.fetcher.serve(calendarFile([standup, offsite]), at: address)
    let again = try #require(await library.refreshCalendarSource(source.id))

    guard case .imported(let count, let missing) = again.result else {
      Issue.record("the refresh did not run")
      return
    }
    #expect(count == 1)
    #expect(missing.map(\.title) == ["Design review"])
    #expect(!library.importedEvents(on: date("2026-10-21")).isEmpty)
    again.removeMissing(missing.map(\.key))
    #expect(library.importedEvents(on: date("2026-10-21")).isEmpty)
    #expect(library.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
  }

  @Test(
    "the events land in the context the source feeds, not the one shown",
    .scenario("calendar-sources", "The source's context"))
  func eventsLandInTheSourcesContext() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let library = mac.launch(on: dir.file("events.jsonl"))
    let family = try library.createContext("Private")
    library.showContext(.default)
    mac.fetcher.serve(calendarFile([standup]), at: try #require(URL(string: secret)))

    library.addCalendarSource(name: "Family", address: secret, context: family)
    let id = try #require(library.calendarSources.first).id
    _ = await library.refreshCalendarSource(id)

    #expect(library.importedEvents(on: date("2026-10-20")).isEmpty)
    library.showContext(family)
    #expect(library.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
  }

  @Test(
    "after a relaunch the source is still there and refreshes from the address the Mac kept",
    .scenario("calendar-sources", "A source survives a relaunch"))
  func sourceSurvivesARelaunch() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let first = mac.launch(on: dir.file("events.jsonl"))
    mac.fetcher.serve(calendarFile([standup]), at: try #require(URL(string: secret)))
    first.addCalendarSource(name: "Work", address: secret, context: .default)

    let relaunched = mac.launch(on: dir.file("events.jsonl"))

    #expect(relaunched.calendarSources.map(\.name) == ["Work"])
    let id = try #require(relaunched.calendarSources.first).id
    let session = try #require(await relaunched.refreshCalendarSource(id))
    #expect(session.result == .imported(count: 1, missing: []))
  }

  @Test(
    "a refresh that fails changes nothing, and says so without giving the address away",
    .scenario("calendar-sources", "A failed refresh"))
  func failedRefreshChangesNothing() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let library = mac.launch(on: dir.file("events.jsonl"))
    let address = try #require(URL(string: secret))
    mac.fetcher.serve(calendarFile([standup]), at: address)
    library.addCalendarSource(name: "Work", address: secret, context: .default)
    let source = try #require(library.calendarSources.first)
    _ = await library.refreshCalendarSource(source.id)
    mac.fetcher.fail(at: address)

    let session = await library.refreshCalendarSource(source.id)

    #expect(session == nil)
    let message = try #require(library.errorMessage)
    #expect(message.contains("Work"))
    #expect(!message.contains("private-4f9a8c"))
    #expect(library.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
  }

  @Test(
    "removing a source forgets its address; the events it brought stay",
    .scenario("calendar-sources", "Removing a source"))
  func removingForgetsTheAddress() async throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = ThisMac()
    let library = mac.launch(on: dir.file("events.jsonl"))
    mac.fetcher.serve(calendarFile([standup]), at: try #require(URL(string: secret)))
    library.addCalendarSource(name: "Work", address: secret, context: .default)
    let source = try #require(library.calendarSources.first)
    _ = await library.refreshCalendarSource(source.id)

    library.removeCalendarSource(source.id)

    #expect(library.calendarSources.isEmpty)
    #expect(try mac.vault.address(of: source.id) == nil)
    #expect(mac.sources.isEmpty)
    #expect(library.importedEvents(on: date("2026-10-20")).map(\.title) == ["Team standup"])
  }
}
