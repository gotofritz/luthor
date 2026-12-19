import LuthorDomain
import LuthorTestSupport
import Testing

private let day = date("2026-12-10")

private func events(on date: CalendarDate = day, in context: ContextID = .default, _ log: [EventEnvelope])
  -> [ImportedEvent]
{
  LibraryState.replay(log).importedEvents(in: context, on: date)
}

@Suite("When events are imported from a calendar")
struct CalendarImportReplayTests {
  @Test(
    "an imported event is listed on its day, earliest first, with all-day events before timed ones",
    .scenario("calendar-import", "Listed on its day"))
  func listedOnItsDay() {
    let log = [
      calendarEventImported("b", "Review", on: "2026-12-10", from: 840, to: 900, lamport: 2),
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, lamport: 3),
      calendarEventImported("c", "Holiday", on: "2026-12-10", lamport: 4),
      calendarEventImported("d", "Other day", on: "2026-12-11", from: 540, to: 570, lamport: 5),
    ]

    #expect(events(log).map(\.title) == ["Holiday", "Standup", "Review"])
  }

  @Test(
    "importing the same event again changes it instead of adding another",
    .scenario("calendar-import", "Importing again changes it"))
  func importingAgainUpserts() {
    let log = [
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, lamport: 2),
      calendarEventImported("a", "Standup (moved)", on: "2026-12-10", from: 600, to: 630, lamport: 3),
    ]

    #expect(events(log).map(\.title) == ["Standup (moved)"])
    #expect(events(log).first?.startMinute == 600)
  }

  @Test(
    "the same UID in another calendar, or another occurrence, is another event",
    .scenario("calendar-import", "Identity"))
  func identityIsCalendarUIDAndOccurrence() {
    let log = [
      calendarEventImported("a", "Mine", on: "2026-12-10", from: 540, to: 570, lamport: 2),
      calendarEventImported("a", "Theirs", on: "2026-12-10", from: 540, to: 570, calendar: "other", lamport: 3),
      calendarEventImported(
        "a", "Moved one", on: "2026-12-10", from: 600, to: 630, occurrence: "20261217T090000Z", lamport: 4),
    ]

    #expect(events(log).count == 3)
  }

  @Test("an event of several days is listed on each of them", .scenario("calendar-import", "Several days"))
  func severalDays() {
    let log = [calendarEventImported("a", "Trip", on: "2026-12-09", endDay: "2026-12-11", lamport: 2)]

    #expect(events(on: date("2026-12-09"), log).count == 1)
    #expect(events(on: date("2026-12-10"), log).count == 1)
    #expect(events(on: date("2026-12-11"), log).count == 1)
    #expect(events(on: date("2026-12-12"), log).isEmpty)
    #expect(events(on: date("2026-12-08"), log).isEmpty)
  }

  @Test(
    "an event is listed only in the context it was imported into", .scenario("calendar-import", "Contexts are separate")
  )
  func contextsAreSeparate() {
    let log = [
      contextCreated("work", "Work", lamport: 1),
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, context: "work", lamport: 2),
    ]

    #expect(events(in: ContextID("work"), log).count == 1)
    #expect(events(in: .default, log).isEmpty)
  }

  @Test(
    "removing an event takes it off its day, and removing it twice changes nothing more",
    .scenario("calendar-import", "Removing"))
  func removing() {
    let log = [
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, lamport: 2),
      calendarEventRemoved("a", lamport: 3),
      calendarEventRemoved("a", lamport: 4),
    ]

    #expect(events(log).isEmpty)
  }

  @Test("deleting the context takes its imported events with it", .scenario("calendar-import", "Deleting the context"))
  func deletingTheContext() {
    let log = [
      contextCreated("work", "Work", lamport: 1),
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, context: "work", lamport: 2),
      contextDeleted("work", lamport: 3),
    ]

    #expect(events(in: ContextID("work"), log).isEmpty)
    #expect(LibraryState.replay(log).importedEventKeys(ofCalendar: "cal").isEmpty)
  }

  @Test(
    "an event whose times make no stretch, or that names a missing context, is ignored and counted",
    .scenario("calendar-import", "Invalid events"),
    arguments: [
      calendarEventImported("a", "No end", on: "2026-12-10", from: 600, to: nil),
      calendarEventImported("a", "Ends before", on: "2026-12-10", from: 600, to: 500),
      calendarEventImported("a", "Past midnight", on: "2026-12-10", from: 600, to: 1500),
      calendarEventImported("a", "Day ends first", on: "2026-12-10", endDay: "2026-12-09"),
      calendarEventImported("a", "Nowhere", on: "2026-12-10", from: 600, to: 660, context: "gone"),
    ])
  func invalidEventsAreIgnored(event: EventEnvelope) {
    let state = LibraryState.replay([event])

    #expect(state.importedEvents(in: .default, on: day).isEmpty)
    #expect(state.ignoredEventCount == 1)
  }

  @Test("replaying in any order gives the same events", .scenario("calendar-import", "Arrival order"))
  func orderDoesNotMatter() {
    let log = [
      calendarEventImported("a", "First", on: "2026-12-10", from: 540, to: 570, lamport: 2),
      calendarEventImported("a", "Second", on: "2026-12-10", from: 600, to: 630, lamport: 3),
      calendarEventImported("b", "Other", on: "2026-12-10", from: 700, to: 730, lamport: 4),
      calendarEventRemoved("b", lamport: 5),
    ]

    #expect(LibraryState.replay(log) == LibraryState.replay(log.reversed()))
    #expect(events(log.reversed()).map(\.title) == ["Second"])
  }

  @Test("a compaction carries imported events over", .scenario("calendar-import", "Kept in a compaction"))
  func compactionKeepsThem() {
    #expect(calendarEventImported("a", "x", on: "2026-12-10", lamport: 2).payload.isBeyondExport)
    #expect(calendarEventRemoved("a", lamport: 3).payload.isBeyondExport)
  }
}
