import LuthorDomain
import LuthorTestSupport
import Testing

private let dec10 = date("2026-12-10")
private let dec11 = date("2026-12-11")

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private func draft(
  _ uid: String, _ title: String = "Event", on day: CalendarDate = dec10, from start: Int? = 540,
  to end: Int? = 600, occurrence: String? = nil
) -> ImportedEventDraft {
  ImportedEventDraft(
    uid: uid, occurrence: occurrence, title: title, start: day, startMinute: start, end: day, endMinute: end)
}

@Suite("When a calendar is imported")
struct CalendarImportCommandTests {
  @Test(
    "each event in the range is written, with ascending counters", .scenario("calendar-import", "Each event is written")
  )
  func writesEachEvent() throws {
    let result = try makeCommands().importCalendar(
      [draft("a"), draft("b", from: 700, to: 760)], calendarID: "cal", in: .default, range: dec10...dec10, log: [])

    #expect(result.events.count == 2)
    #expect(Set(result.events.map(\.lamport)).count == 2)
    #expect(LibraryState.replay(result.events).importedEvents(in: .default, on: dec10).map(\.key.uid) == ["a", "b"])
    #expect(result.missing.isEmpty)
  }

  @Test(
    "events outside the range, or that make no stretch, are left out", .scenario("calendar-import", "Filtered by date"))
  func filtersByDate() throws {
    let result = try makeCommands().importCalendar(
      [draft("in"), draft("later", on: dec11), draft("broken", from: 700, to: 600)],
      calendarID: "cal", in: .default, range: dec10...dec10, log: [])

    #expect(LibraryState.replay(result.events).importedEvents(in: .default, on: dec10).map(\.key.uid) == ["in"])
    #expect(result.events.count == 1)
  }

  @Test("an event that spans into the range is imported", .scenario("calendar-import", "A spanning event"))
  func spanningEventsOverlap() throws {
    let trip = ImportedEventDraft(
      uid: "trip", occurrence: nil, title: "Trip", start: date("2026-12-08"), startMinute: nil, end: dec10,
      endMinute: nil)

    let result = try makeCommands().importCalendar(
      [trip], calendarID: "cal", in: .default, range: dec10...dec11, log: [])

    #expect(result.events.count == 1)
  }

  @Test(
    "importing the same file again writes nothing, and a changed event writes one event",
    .scenario("calendar-import", "Importing again"))
  func reimportingUpserts() throws {
    let commands = makeCommands()
    let first = try commands.importCalendar(
      [draft("a"), draft("b")], calendarID: "cal", in: .default, range: dec10...dec10, log: [])

    let again = try commands.importCalendar(
      [draft("a"), draft("b", "Renamed")], calendarID: "cal", in: .default, range: dec10...dec10, log: first.events)

    #expect(again.events.count == 1)
    #expect(
      LibraryState.replay(first.events + again.events).importedEvents(in: .default, on: dec10).map(\.title)
        == ["Event", "Renamed"])
  }

  @Test(
    "an event the source no longer has is offered for removal, not removed",
    .scenario("calendar-import", "Gone events are offered"))
  func goneEventsAreOffered() throws {
    let first = try makeCommands().importCalendar(
      [draft("a"), draft("b"), draft("later", on: dec11)], calendarID: "cal", in: .default,
      range: dec10...dec11, log: [])

    let again = try makeCommands().importCalendar(
      [draft("a")], calendarID: "cal", in: .default, range: dec10...dec10, log: first.events)

    #expect(again.missing == [ImportedEventKey(calendarID: "cal", uid: "b", occurrence: nil)])
    #expect(again.events.isEmpty)
  }

  @Test("another calendar's events are never offered for removal", .scenario("calendar-import", "Other calendars"))
  func otherCalendarsAreLeftAlone() throws {
    let log = [calendarEventImported("x", "Theirs", on: "2026-12-10", from: 540, to: 600, calendar: "other")]

    let result = try makeCommands().importCalendar(
      [draft("a")], calendarID: "cal", in: .default, range: dec10...dec10, log: log)

    #expect(result.missing.isEmpty)
  }

  @Test("a blank title is imported as Untitled event", .scenario("calendar-import", "A blank title"))
  func blankTitle() throws {
    let result = try makeCommands().importCalendar(
      [draft("a", "  ")], calendarID: "cal", in: .default, range: dec10...dec10, log: [])

    #expect(
      LibraryState.replay(result.events).importedEvents(in: .default, on: dec10).map(\.title) == ["Untitled event"])
  }

  @Test("a context that does not exist is refused", .scenario("calendar-import", "A missing context"))
  func missingContext() {
    #expect(throws: CommandError.noContext(ContextID("gone"))) {
      try makeCommands().importCalendar(
        [draft("a")], calendarID: "cal", in: ContextID("gone"), range: dec10...dec10, log: [])
    }
  }

  @Test(
    "removing the events confirmed writes a removal for each one that exists",
    .scenario("calendar-import", "Removing confirmed events"))
  func removingConfirmedEvents() throws {
    let commands = makeCommands()
    let imported = try commands.importCalendar(
      [draft("a"), draft("b")], calendarID: "cal", in: .default, range: dec10...dec10, log: [])
    let keys = [
      ImportedEventKey(calendarID: "cal", uid: "a", occurrence: nil),
      ImportedEventKey(calendarID: "cal", uid: "nothing", occurrence: nil),
    ]

    let removal = commands.removeImportedEvents(keys, log: imported.events)

    #expect(removal.count == 1)
    #expect(
      LibraryState.replay(imported.events + removal).importedEvents(in: .default, on: dec10).map(\.key.uid) == ["b"])
  }
}
