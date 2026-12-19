import Foundation
import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
private struct Setup {
  let library: LibraryViewModel
  let vault = InMemoryCalendarURLVault()
  let fetcher = StubCalendarFetcher()
  let log = InMemoryEventLog()

  init(sources: [CalendarSource] = []) {
    library = LibraryViewModel(
      log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-12-09") }, calendarSources: sources, calendarURLs: vault, calendarFetcher: fetcher)
    library.reload()
  }
}

private let address = "https://calendar.example.com/private-4f9a8c/basic.ics"
private let file =
  "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Standup\r\n"
  + "DTSTART:20261210T090000Z\r\nDTEND:20261210T093000Z\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"

@MainActor
@Suite("When a calendar source is added")
struct CalendarSourceAddingTests {
  @Test(
    "its name and context are listed, and its address is held by the vault only",
    .scenario("calendar-sources", "Listed"))
  func listedWithTheAddressInTheVault() throws {
    let set = Setup()
    var told: [[CalendarSource]] = []
    set.library.onCalendarSourcesChanged = { told.append($0) }

    #expect(set.library.addCalendarSource(name: " Work ", address: address, context: .default))

    let source = try #require(set.library.calendarSources.first)
    #expect(source.name == "Work")
    #expect(source.contextID == .default)
    #expect(try set.vault.address(of: source.id)?.absoluteString == address)
    #expect(told == [[source]])
    #expect(!String(describing: source).contains("private-4f9a8c"))
  }

  @Test("a webcal address is kept as https", .scenario("calendar-sources", "A webcal address"))
  func webcalBecomesHTTPS() throws {
    let set = Setup()

    set.library.addCalendarSource(
      name: "Work", address: "webcal://calendar.example.com/private-4f9a8c/basic.ics", context: .default)

    let source = try #require(set.library.calendarSources.first)
    #expect(try set.vault.address(of: source.id)?.absoluteString == address)
  }

  @Test(
    "a blank name, a name already used, an address that is not a web address or a missing context is refused",
    .scenario("calendar-sources", "Refused"),
    arguments: [
      ("  ", address, ContextID.default),
      ("Work", "not an address", ContextID.default),
      ("Work", "file:///etc/passwd", ContextID.default),
      ("Work", "https://", ContextID.default),
      ("Work", address, ContextID("nowhere")),
      ("existing", address, ContextID.default),
    ])
  func refused(name: String, address: String, context: ContextID) {
    let set = Setup()
    set.library.addCalendarSource(
      name: "Existing", address: "https://calendar.example.com/first.ics", context: .default)

    #expect(!set.library.addCalendarSource(name: name, address: address, context: context))

    #expect(set.library.calendarSources.map(\.name) == ["Existing"])
  }

  @Test("a refusal says why and adds nothing", .scenario("calendar-sources", "A refusal says why"))
  func refusalSaysWhy() {
    let set = Setup()

    #expect(!set.library.addCalendarSource(name: "Work", address: "not an address", context: .default))

    #expect(set.library.calendarSources.isEmpty)
    #expect(set.library.errorMessage != nil)
    #expect(set.library.errorMessage?.contains("not an address") == false)
  }

  @Test("removing it forgets the address and tells the app", .scenario("calendar-sources", "Removing forgets"))
  func removingForgets() throws {
    let set = Setup()
    set.library.addCalendarSource(name: "Work", address: address, context: .default)
    let source = try #require(set.library.calendarSources.first)
    var told: [[CalendarSource]] = []
    set.library.onCalendarSourcesChanged = { told.append($0) }

    set.library.removeCalendarSource(source.id)

    #expect(set.library.calendarSources.isEmpty)
    #expect(try set.vault.address(of: source.id) == nil)
    #expect(told == [[]])
  }
}

@MainActor
@Suite("When a calendar source is refreshed")
struct CalendarSourceRefreshTests {
  @Test("the events go in under the source's name", .scenario("calendar-sources", "Events go in under the name"))
  func eventsGoInUnderTheName() async throws {
    let set = Setup()
    set.library.addCalendarSource(name: "Work", address: address, context: .default)
    set.fetcher.serve(file, at: try #require(URL(string: address)))

    let id = try #require(set.library.calendarSources.first).id
    let session = await set.library.refreshCalendarSource(id)

    #expect(session?.name == "Work")
    #expect(set.library.importedEvents(on: date("2026-12-10")).map(\.title) == ["Standup"])
  }

  @Test("a file with no events says so and writes nothing", .scenario("calendar-sources", "An empty calendar"))
  func emptyFile() async throws {
    let set = Setup()
    set.library.addCalendarSource(name: "Work", address: address, context: .default)
    set.fetcher.serve("BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n", at: try #require(URL(string: address)))

    let id = try #require(set.library.calendarSources.first).id
    let session = await set.library.refreshCalendarSource(id)

    #expect(session == nil)
    #expect(set.library.errorMessage != nil)
  }

  @Test(
    "a source whose address this Mac does not hold cannot be refreshed",
    .scenario("calendar-sources", "No address on this Mac"))
  func noAddressHere() async throws {
    let set = Setup(sources: [CalendarSource(id: "lost", name: "Work", contextID: .default)])

    let session = await set.library.refreshCalendarSource("lost")

    #expect(session == nil)
    #expect(set.fetcher.requests.isEmpty)
    #expect(set.library.errorMessage?.contains("Work") == true)
  }

  @Test("a source that is not listed is ignored", .scenario("calendar-sources", "An unknown source"))
  func unknownSource() async {
    let set = Setup()

    let session = await set.library.refreshCalendarSource("nope")

    #expect(session == nil)
    #expect(set.fetcher.requests.isEmpty)
  }

  @Test(
    "a context that was deleted since reports the failure and writes nothing",
    .scenario("calendar-sources", "The context is gone"))
  func contextGone() async throws {
    let set = Setup()
    set.library.createContext(named: "Private")
    let other = try #require(set.library.contexts.first { $0.name == "Private" }).id
    set.library.addCalendarSource(name: "Family", address: address, context: other)
    set.fetcher.serve(file, at: try #require(URL(string: address)))
    set.library.deleteContext(other)

    let id = try #require(set.library.calendarSources.first).id
    let session = await set.library.refreshCalendarSource(id)

    #expect(session == nil)
    #expect(set.library.errorMessage != nil)
  }
}
