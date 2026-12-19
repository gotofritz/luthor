import LuthorDomain
import LuthorTestSupport
import Testing

private let day = date("2026-12-10")

private let base = [
  captured("t1", "Prepare slides", lamport: 1),
  calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, lamport: 2),
]

private func key(_ uid: String, occurrence: String? = nil) -> ImportedEventKey {
  ImportedEventKey(calendarID: "cal", uid: uid, occurrence: occurrence)
}

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When an imported event is matched to a task")
struct CalendarEventMatchReplayTests {
  @Test("the event knows its task", .scenario("calendar-matching", "The event knows its task"))
  func eventKnowsItsTask() {
    let state = LibraryState.replay(base + [calendarEventMatched("a", to: "t1")])

    #expect(state.matchedTask(of: key("a")) == TaskID("t1"))
    #expect(state.matchedTask(of: key("b")) == nil)
  }

  @Test("matching it again to another task changes the match", .scenario("calendar-matching", "Matching again"))
  func matchingAgainChangesIt() {
    let log =
      base + [
        captured("t2", "Write notes", lamport: 3), calendarEventMatched("a", to: "t1", lamport: 4),
        calendarEventMatched("a", to: "t2", lamport: 5),
      ]

    #expect(LibraryState.replay(log).matchedTask(of: key("a")) == TaskID("t2"))
  }

  @Test(
    "unmatching it leaves it as an event of its own, and unmatching it twice changes nothing more",
    .scenario("calendar-matching", "Unmatching"))
  func unmatching() {
    let log =
      base + [
        calendarEventMatched("a", to: "t1", lamport: 4), calendarEventUnmatched("a", lamport: 5),
        calendarEventUnmatched("a", lamport: 6),
      ]
    let state = LibraryState.replay(log)

    #expect(state.matchedTask(of: key("a")) == nil)
    #expect(state.importedEvent(key("a")) != nil)
  }

  @Test("an occurrence of a repeating event is matched on its own", .scenario("calendar-matching", "Occurrences apart"))
  func occurrencesAreMatchedApart() {
    let log = [
      captured("t1", "Prepare slides", lamport: 1),
      calendarEventImported("a", "Weekly", on: "2026-12-10", from: 540, to: 570, occurrence: "o1", lamport: 2),
      calendarEventImported("a", "Weekly", on: "2026-12-17", from: 540, to: 570, occurrence: "o2", lamport: 3),
      calendarEventMatched("a", to: "t1", occurrence: "o1", lamport: 4),
    ]
    let state = LibraryState.replay(log)

    #expect(state.matchedTask(of: key("a", occurrence: "o1")) == TaskID("t1"))
    #expect(state.matchedTask(of: key("a", occurrence: "o2")) == nil)
  }

  @Test("importing the event again keeps its match", .scenario("calendar-matching", "Importing again keeps the match"))
  func reimportKeepsTheMatch() {
    let log =
      base + [
        calendarEventMatched("a", to: "t1", lamport: 4),
        calendarEventImported("a", "Standup (moved)", on: "2026-12-10", from: 600, to: 630, lamport: 5),
      ]

    #expect(LibraryState.replay(log).matchedTask(of: key("a")) == TaskID("t1"))
  }

  @Test(
    "removing the event, deleting the task or deleting the context takes the match away",
    .scenario("calendar-matching", "A match goes with what it links"))
  func matchGoesWithWhatItLinks() {
    let removed = base + [calendarEventMatched("a", to: "t1", lamport: 4), calendarEventRemoved("a", lamport: 5)]
    let deleted = base + [calendarEventMatched("a", to: "t1", lamport: 4), taskDeleted("t1", lamport: 5)]
    let work = [
      contextCreated("work", "Work", lamport: 1),
      captured("t1", "Prepare slides", context: "work", lamport: 2),
      calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, context: "work", lamport: 3),
      calendarEventMatched("a", to: "t1", lamport: 4), contextDeleted("work", lamport: 5),
    ]

    #expect(LibraryState.replay(removed).matchedTask(of: key("a")) == nil)
    #expect(LibraryState.replay(deleted).matchedTask(of: key("a")) == nil)
    #expect(LibraryState.replay(work).matchedTask(of: key("a")) == nil)
  }

  @Test(
    "a match to a task that does not exist, or for an event not held, is set aside",
    .scenario("calendar-matching", "Unknown ends"))
  func unknownEndsAreIgnored() {
    let noTask = LibraryState.replay(base + [calendarEventMatched("a", to: "nope", lamport: 4)])
    let noEvent = LibraryState.replay(base + [calendarEventMatched("zzz", to: "t1", lamport: 4)])

    #expect(noTask.matchedTask(of: key("a")) == nil)
    #expect(noEvent.matchedTask(of: key("zzz")) == nil)
    #expect(noTask.ignoredEvents[.itemMissing] == 1)
    #expect(noEvent.ignoredEvents[.itemMissing] == 1)
  }

  @Test("a task completed after the match stays matched", .scenario("calendar-matching", "A completed task"))
  func completedTaskStaysMatched() {
    let log = base + [calendarEventMatched("a", to: "t1", lamport: 4), completed("t1", lamport: 5)]

    #expect(LibraryState.replay(log).matchedTask(of: key("a")) == TaskID("t1"))
  }

  @Test("the events matched to a task are listed", .scenario("calendar-matching", "The events of a task"))
  func eventsOfATask() {
    let log =
      base + [
        calendarEventImported("b", "Review", on: "2026-12-11", from: 540, to: 570, lamport: 3),
        calendarEventMatched("a", to: "t1", lamport: 4), calendarEventMatched("b", to: "t1", lamport: 5),
      ]

    #expect(LibraryState.replay(log).matchedEvents(of: TaskID("t1")).map(\.title) == ["Standup", "Review"])
  }
}

@Suite("When the user matches an event with a command")
struct CalendarEventMatchCommandTests {
  @Test("matching writes one event, and the state shows it", .scenario("calendar-matching", "Matching writes an event"))
  func matchWritesAnEvent() throws {
    let events = try makeCommands().matchImportedEvent(key("a"), to: TaskID("t1"), log: base)

    #expect(events.count == 1)
    #expect(LibraryState.replay(base + events).matchedTask(of: key("a")) == TaskID("t1"))
    #expect(events[0].lamport > 2)
  }

  @Test("matching to the task it already has writes nothing", .scenario("calendar-matching", "The same task"))
  func matchingTheSameTaskIsANoOp() throws {
    let log = base + [calendarEventMatched("a", to: "t1")]

    #expect(try makeCommands().matchImportedEvent(key("a"), to: TaskID("t1"), log: log).isEmpty)
  }

  @Test(
    "an event that is not held, or a task that does not exist, is refused",
    .scenario("calendar-matching", "Unknown ends are refused"))
  func unknownEndsAreRefused() {
    #expect(throws: CommandError.noImportedEvent(key("zzz"))) {
      try makeCommands().matchImportedEvent(key("zzz"), to: TaskID("t1"), log: base)
    }
    #expect(throws: CommandError.unknownTask(TaskID("nope"))) {
      try makeCommands().matchImportedEvent(key("a"), to: TaskID("nope"), log: base)
    }
  }

  @Test(
    "unmatching writes one event, and nothing for an event that is not matched",
    .scenario("calendar-matching", "Unmatching writes an event"))
  func unmatching() throws {
    let log = base + [calendarEventMatched("a", to: "t1")]

    let events = try makeCommands().unmatchImportedEvent(key("a"), log: log)
    #expect(events.count == 1)
    #expect(LibraryState.replay(log + events).matchedTask(of: key("a")) == nil)
    #expect(try makeCommands().unmatchImportedEvent(key("a"), log: base).isEmpty)
  }
}

@Suite("When a match is undone")
struct CalendarEventMatchUndoTests {
  @Test(
    "undoing a match unmatches the event, and redo matches it again", .scenario("calendar-matching", "Undoing a match"))
  func undoingAMatch() throws {
    let state = LibraryState.replay(base)
    let events = try makeCommands().matchImportedEvent(key("a"), to: TaskID("t1"), log: base)
    let step = try #require(state.undoStep(for: events.map(\.payload)))

    let undone = LibraryState.replay(
      base + events
        + step.backward.enumerated().map { offset, payload in
          EventEnvelope(
            id: EventID("u\(offset)"), deviceID: DeviceID("mac"), lamport: 10 + UInt64(offset), payload: payload)
        })
    #expect(undone.matchedTask(of: key("a")) == nil)
    #expect(step.isRedoable)
  }

  @Test(
    "undoing a rematch puts the earlier task back, and undoing an unmatch puts the match back",
    .scenario("calendar-matching", "Undoing changes"))
  func undoingChangesPutsBackTheEarlierMatch() throws {
    let log = base + [captured("t2", "Write notes", lamport: 3), calendarEventMatched("a", to: "t1", lamport: 4)]
    let state = LibraryState.replay(log)

    let rematch = try #require(
      state.undoStep(for: [
        .calendarEventMatched(CalendarEventMatched(calendarID: "cal", uid: "a", occurrence: nil, taskID: TaskID("t2")))
      ]))
    let unmatch = try #require(
      state.undoStep(for: [
        .calendarEventUnmatched(CalendarEventUnmatched(calendarID: "cal", uid: "a", occurrence: nil))
      ]))

    #expect(
      rematch.backward == [
        .calendarEventMatched(CalendarEventMatched(calendarID: "cal", uid: "a", occurrence: nil, taskID: TaskID("t1")))
      ])
    #expect(
      unmatch.backward == [
        .calendarEventMatched(CalendarEventMatched(calendarID: "cal", uid: "a", occurrence: nil, taskID: TaskID("t1")))
      ])
  }
}
