import LuthorDomain
import LuthorStore
import Testing

@Suite("When the checked-in golden log is read")
struct GoldenLogTests {
  private func events() throws -> [EventEnvelope] {
    try GoldenLogFixture.events()
  }

  @Test("every line decodes")
  func everyLineDecodes() throws {
    #expect(try events().count == GoldenLogFixture.lines.count)
  }

  @Test("every event type has a line, so none is left unguarded", .scenario("event-log", "Every event type is guarded"))
  func everyTypeHasALine() throws {
    let used = Set(
      try GoldenLogFixture.lines.compactMap { line in
        EventLine.knownTypes.first { line.hasSuffix("\"type\":\"" + $0 + "\"}") }
      })
    #expect(used == Set(EventLine.knownTypes))
  }

  @Test("some lines carry the time they were written and some do not, so both stay guarded")
  func someLinesCarryATime() throws {
    let times = try events().map(\.writtenAt)

    #expect(times.contains { $0 != nil })
    #expect(times.contains { $0 == nil })
  }

  @Test("each event writes back to a line that decodes to the same event")
  func eachEventRoundTrips() throws {
    for event in try events() {
      #expect(try EventLine.decode(EventLine.encode(event)) == event)
    }
  }

  @Test("it replays to the contexts, tasks and projects it describes")
  func replaysToTheDescribedState() throws {
    let state = LibraryState.replay(try events())

    #expect(state.context(named: "Work") != nil)
    #expect(state.context(named: "Home") != nil)
    #expect(state.context(named: "Private") == nil)
  }

  @Test("it replays to the imported calendar events it describes, an upsert and a removal included")
  func replaysToTheImportedEvents() throws {
    let state = LibraryState.replay(try events())
    let work = ContextID("work")

    let standup = state.importedEvents(in: work, on: try #require(CalendarDate(isoString: "2026-12-10")))
    let holiday = state.importedEvents(in: work, on: try #require(CalendarDate(isoString: "2026-12-25")))

    #expect(standup.map(\.title) == ["Standup"])
    #expect(standup.first?.startMinute == 540)
    #expect(holiday.map(\.title) == ["Holiday"])
    #expect(holiday.first?.isAllDay == true)
    #expect(state.importedEventKeys(ofCalendar: "google").count == 3)
  }

  @Test("it replays to the match of an imported event to a task, an unmatch included")
  func replaysToTheMatchedEvents() throws {
    let state = LibraryState.replay(try events())
    let standup = ImportedEventKey(calendarID: "google", uid: "abc-1@example.com", occurrence: nil)
    let retro = ImportedEventKey(calendarID: "google", uid: "retro-1@example.com", occurrence: "20261217T150000Z")

    #expect(state.matchedTask(of: standup) == TaskID("t1"))
    #expect(state.importedEvent(retro) != nil)
    #expect(state.matchedTask(of: retro) == nil)
  }

  @Test("replay sets aside only the events the golden log holds to be set aside, and counts them by reason")
  func replayIgnoresOnlyWhatIsExpected() throws {
    // The golden log keeps a few events that replay rightly refuses (a setting that is gone, an item made twice,
    // placements that are not allowed, an edit to an item that is not open). A change that moves one of them to
    // another reason, or makes replay ignore one more, changes what an old log means: fix the change.
    let expected: [IgnoredReason: Int] = [.unknownSetting: 1, .invalidPlacement: 2]

    #expect(LibraryState.replay(try events()).ignoredEvents == expected)
  }

  @Test(
    "it replays to the library the checked-in state describes, so an old log keeps its meaning",
    .scenario("event-log", "The golden log keeps its meaning"))
  func replaysToTheCheckedInState() throws {
    let state = LibraryState.replay(try events())

    #expect(try LibraryText.export(state.export()) == GoldenLogFixture.expectedState)
  }

  @Test("the same events in reverse order give the same state", .scenario("event-log", "Any arrival order"))
  func reversedOrderGivesTheSameState() throws {
    let all = try events()

    #expect(LibraryState.replay(all.reversed()) == LibraryState.replay(all))
  }

  @Test("the same events twice give the same state", .scenario("event-log", "Duplicates"))
  func duplicatesGiveTheSameState() throws {
    let all = try events()

    #expect(LibraryState.replay(all + all) == LibraryState.replay(all))
  }

  @Test("an event of a type from the future changes nothing")
  func aFutureEventChangesNothing() throws {
    let future = #"{"data":{"taskID":"t1"},"device":"phone","id":"e99","lamport":99,"type":"TaskSnoozed"}"#
    let lines = try GoldenLogFixture.lines + [future]
    let read = try lines.compactMap { try EventLine.decodeIfKnown($0) }

    let known = try events()

    #expect(LibraryState.replay(read) == LibraryState.replay(known))
  }
}
