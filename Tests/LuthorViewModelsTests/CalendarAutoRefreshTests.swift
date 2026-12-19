import Foundation
import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

/// A clock the tests move by hand.
private final class HandClock {
  var now = Date(timeIntervalSince1970: 1_796_000_000)
  func advance(minutes: Int) { now = now.addingTimeInterval(Double(minutes) * 60) }
}

@MainActor
private struct Setup {
  let library: LibraryViewModel
  let vault = InMemoryCalendarURLVault()
  let fetcher = StubCalendarFetcher()
  let log = InMemoryEventLog()
  let clock = HandClock()
  let diagnostics = DiagnosticBox()
  let url = URL(string: "https://calendar.example.com/private-4f9a8c/basic.ics")!

  init() {
    let clock = clock
    library = LibraryViewModel(
      log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-12-09") }, instant: { clock.now }, calendarURLs: vault, calendarFetcher: fetcher)
    library.reload()
    let diagnostics = diagnostics
    library.onDiagnostic = { diagnostics.lines.append($0) }
  }

  /// Adds "Work" and ticks Refresh automatically at `minutes`.
  @discardableResult
  func subscribe(autoRefresh minutes: Int? = 60) throws -> String {
    library.addCalendarSource(name: "Work", address: url.absoluteString, context: .default)
    let id = try #require(library.calendarSources.first).id
    if let minutes { library.setCalendarAutoRefresh(id, enabled: true, minutes: minutes) }
    return id
  }
}

@MainActor
private final class DiagnosticBox {
  var lines: [String] = []
}

private func calendar(_ events: [(uid: String, title: String)]) -> String {
  "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n"
    + events.map {
      "BEGIN:VEVENT\r\nUID:\($0.uid)\r\nSUMMARY:\($0.title)\r\n"
        + "DTSTART:20261210T090000Z\r\nDTEND:20261210T093000Z\r\nEND:VEVENT\r\n"
    }.joined() + "END:VCALENDAR\r\n"
}

@Suite("A subscribed calendar's refresh settings")
struct CalendarSourceRefreshSettingsTests {
  @Test(
    "a new source does not refresh by itself, and would every 60 minutes", .scenario("calendar-sources", "Defaults"))
  func defaults() {
    let source = CalendarSource(id: "a", name: "Work", contextID: .default)

    #expect(!source.autoRefresh)
    #expect(source.refreshMinutes == 60)
  }

  @Test(
    "a source kept before refreshing existed still decodes, with the defaults",
    .scenario("calendar-sources", "An older source"))
  func decodesWithoutTheNewFields() throws {
    let kept = #"{"id":"a","name":"Work","contextID":"default"}"#

    let source = try JSONDecoder().decode(CalendarSource.self, from: Data(kept.utf8))

    #expect(source.name == "Work")
    #expect(!source.autoRefresh)
    #expect(source.refreshMinutes == 60)
  }

  @Test(
    "the tickbox and the minutes survive being kept and read back", .scenario("calendar-sources", "Kept and read back"))
  func roundTrips() throws {
    var source = CalendarSource(id: "a", name: "Work", contextID: .default)
    source.autoRefresh = true
    source.refreshMinutes = 15

    let back = try JSONDecoder().decode(CalendarSource.self, from: JSONEncoder().encode(source))

    #expect(back == source)
  }
}

@MainActor
@Suite("When Refresh automatically is set on a calendar source")
struct CalendarAutoRefreshSettingTests {
  @Test("it is kept, and the app is told so it keeps it on this Mac", .scenario("calendar-sources", "Kept per Mac"))
  func keptPerMac() throws {
    let set = Setup()
    let id = try set.subscribe(autoRefresh: nil)
    var told: [[CalendarSource]] = []
    set.library.onCalendarSourcesChanged = { told.append($0) }

    set.library.setCalendarAutoRefresh(id, enabled: true, minutes: 30)

    let source = try #require(set.library.calendarSources.first)
    #expect(source.autoRefresh)
    #expect(source.refreshMinutes == 30)
    #expect(told == [[source]])
  }

  @Test(
    "minutes outside what makes sense are held to it", .scenario("calendar-sources", "The minutes are held"),
    arguments: [(0, 5), (-3, 5), (1, 5), (90, 90), (100_000, 10_080)])
  func minutesAreHeld(asked: Int, kept: Int) throws {
    let set = Setup()
    let id = try set.subscribe(autoRefresh: nil)

    set.library.setCalendarAutoRefresh(id, enabled: true, minutes: asked)

    #expect(set.library.calendarSources.first?.refreshMinutes == kept)
  }

  @Test("a source that is not listed is ignored", .scenario("calendar-sources", "An unlisted source"))
  func unknownSource() {
    let set = Setup()
    var told = 0
    set.library.onCalendarSourcesChanged = { _ in told += 1 }

    set.library.setCalendarAutoRefresh("nope", enabled: true, minutes: 30)

    #expect(told == 0)
  }
}

@MainActor
@Suite("When calendars are refreshed automatically")
struct CalendarAutoRefreshRunTests {
  @Test("a source that is not ticked is never fetched", .scenario("calendar-sources", "Not ticked"))
  func notTickedNotFetched() async throws {
    let set = Setup()
    try set.subscribe(autoRefresh: nil)
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)

    await set.library.refreshDueCalendars()
    set.clock.advance(minutes: 600)
    await set.library.refreshDueCalendars()

    #expect(set.fetcher.requests.isEmpty)
  }

  @Test(
    "a ticked source is fetched and imported as a manual import would",
    .scenario("calendar-sources", "Fetched and imported"))
  func fetchedAndImported() async throws {
    let set = Setup()
    try set.subscribe()
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)

    await set.library.refreshDueCalendars()

    #expect(set.library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Standup"])
    #expect(set.library.errorMessage == nil)
  }

  @Test(
    "it is fetched again only once its minutes have passed", .scenario("calendar-sources", "Waiting for the interval"))
  func waitsForTheInterval() async throws {
    let set = Setup()
    try set.subscribe(autoRefresh: 30)
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)

    await set.library.refreshDueCalendars()
    set.clock.advance(minutes: 29)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 1)

    set.clock.advance(minutes: 1)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 2)

    set.clock.advance(minutes: 30)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 3)
  }

  @Test("unchanged events write nothing", .scenario("calendar-sources", "Unchanged writes nothing"))
  func unchangedWritesNothing() async throws {
    let set = Setup()
    try set.subscribe()
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)
    await set.library.refreshDueCalendars()
    let written = set.log.events.count

    set.clock.advance(minutes: 60)
    await set.library.refreshDueCalendars()

    #expect(set.fetcher.requests.count == 2)
    #expect(set.log.events.count == written)
  }

  @Test(
    "a manual refresh counts, so the next automatic one is an interval after it",
    .scenario("calendar-sources", "A manual refresh counts"))
  func manualRefreshCounts() async throws {
    let set = Setup()
    let id = try set.subscribe()
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)
    await set.library.refreshDueCalendars()
    set.clock.advance(minutes: 40)

    _ = await set.library.refreshCalendarSource(id)
    set.clock.advance(minutes: 40)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 2)

    set.clock.advance(minutes: 20)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 3)
  }

  @Test("each ticked source keeps its own interval", .scenario("calendar-sources", "Own intervals"))
  func ownIntervals() async throws {
    let set = Setup()
    try set.subscribe(autoRefresh: 30)
    let other = URL(string: "https://calendar.example.com/other.ics")!
    set.library.addCalendarSource(name: "Home", address: other.absoluteString, context: .default)
    let home = try #require(set.library.calendarSources.last).id
    set.library.setCalendarAutoRefresh(home, enabled: true, minutes: 120)
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)
    set.fetcher.serve(calendar([("b", "Dinner")]), at: other)
    await set.library.refreshDueCalendars()

    set.clock.advance(minutes: 30)
    await set.library.refreshDueCalendars()

    #expect(set.fetcher.requests.filter { $0 == set.url }.count == 2)
    #expect(set.fetcher.requests.filter { $0 == other }.count == 1)
  }
}

@MainActor
@Suite("When an automatic refresh fails")
struct CalendarAutoRefreshFailureTests {
  @Test(
    "it is reported in the diagnostics log, with no message for the window",
    .scenario("calendar-sources", "Quietly diagnosed"))
  func quietlyDiagnosed() async throws {
    let set = Setup()
    try set.subscribe()
    set.fetcher.fail(at: set.url)

    await set.library.refreshDueCalendars()

    #expect(set.diagnostics.lines.count == 1)
    #expect(set.diagnostics.lines.first?.contains("Work") == true)
    #expect(set.diagnostics.lines.first?.contains("private-4f9a8c") == false)
    #expect(set.library.errorMessage == nil)
  }

  @Test("it is tried again at the next interval, and not before", .scenario("calendar-sources", "Tried again later"))
  func triedAgainLater() async throws {
    let set = Setup()
    try set.subscribe(autoRefresh: 30)
    set.fetcher.fail(at: set.url)
    await set.library.refreshDueCalendars()
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)

    set.clock.advance(minutes: 29)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 1)

    set.clock.advance(minutes: 1)
    await set.library.refreshDueCalendars()
    #expect(set.fetcher.requests.count == 2)
    #expect(set.library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Standup"])
  }

  @Test(
    "an address this Mac does not hold is diagnosed too, without a message",
    .scenario("calendar-sources", "No address on this Mac, automatically"))
  func noAddressHere() async throws {
    let set = Setup()
    let id = try set.subscribe()
    try set.vault.forget(id)

    await set.library.refreshDueCalendars()

    #expect(set.diagnostics.lines.count == 1)
    #expect(set.fetcher.requests.isEmpty)
    #expect(set.library.errorMessage == nil)
  }

  @Test(
    "an empty calendar is diagnosed and writes nothing",
    .scenario("calendar-sources", "An empty calendar, automatically"))
  func emptyCalendar() async throws {
    let set = Setup()
    try set.subscribe()
    set.fetcher.serve("BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n", at: set.url)

    await set.library.refreshDueCalendars()

    #expect(set.diagnostics.lines.count == 1)
    #expect(set.library.errorMessage == nil)
    #expect(set.log.events.isEmpty)
  }
}

@MainActor
@Suite("When a refreshed calendar no longer has an event")
struct CalendarAutoRefreshRemovalOfferTests {
  private func twoThenOne(_ set: Setup) async throws -> String {
    let id = try set.subscribe()
    set.fetcher.serve(calendar([("a", "Standup"), ("b", "Dinner")]), at: set.url)
    await set.library.refreshDueCalendars()
    set.fetcher.serve(calendar([("a", "Standup")]), at: set.url)
    set.clock.advance(minutes: 60)
    await set.library.refreshDueCalendars()
    return id
  }

  @Test("nothing is removed by itself: the event stays on its day", .scenario("calendar-sources", "Stays on its day"))
  func staysOnItsDay() async throws {
    let set = Setup()
    _ = try await twoThenOne(set)

    #expect(Set(set.library.importedEvents(on: date("2026-12-10")).map(\.title)) == ["Standup", "Dinner"])
  }

  @Test("it is offered for removal, until the user confirms", .scenario("calendar-sources", "Offered"))
  func offered() async throws {
    let set = Setup()
    let id = try await twoThenOne(set)

    let offer = try #require(set.library.calendarRemovalOffer(of: id))
    #expect(offer.missingEvents.map(\.title) == ["Dinner"])

    offer.removeMissing(offer.missingEvents.map(\.key))
    #expect(set.library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Standup"])
    #expect(set.library.calendarRemovalOffer(of: id) == nil)
  }

  @Test("a later refresh that finds nothing missing withdraws the offer", .scenario("calendar-sources", "Withdrawn"))
  func withdrawnWhenNothingIsMissing() async throws {
    let set = Setup()
    let id = try await twoThenOne(set)
    set.fetcher.serve(calendar([("a", "Standup"), ("b", "Dinner")]), at: set.url)

    set.clock.advance(minutes: 60)
    await set.library.refreshDueCalendars()

    #expect(set.library.calendarRemovalOffer(of: id) == nil)
  }

  @Test("keeping them all dismisses the offer", .scenario("calendar-sources", "Keep all"))
  func keepAll() async throws {
    let set = Setup()
    let id = try await twoThenOne(set)

    set.library.dismissCalendarRemovalOffer(of: id)

    #expect(set.library.calendarRemovalOffer(of: id) == nil)
    #expect(Set(set.library.importedEvents(on: date("2026-12-10")).map(\.title)) == ["Standup", "Dinner"])
  }

  @Test("removing the source drops its offer", .scenario("calendar-sources", "Removing the source drops the offer"))
  func removingTheSource() async throws {
    let set = Setup()
    let id = try await twoThenOne(set)

    set.library.removeCalendarSource(id)

    #expect(set.library.calendarRemovalOffer(of: id) == nil)
  }

  @Test(
    "a failed fetch keeps the offer made before it", .scenario("calendar-sources", "A failed fetch keeps the offer"))
  func failureKeepsTheOffer() async throws {
    let set = Setup()
    let id = try await twoThenOne(set)
    set.fetcher.fail(at: set.url)

    set.clock.advance(minutes: 60)
    await set.library.refreshDueCalendars()

    #expect(set.library.calendarRemovalOffer(of: id) != nil)
  }
}
