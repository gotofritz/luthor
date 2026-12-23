import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let log = [captured("t1", "write report", lamport: 1)]

private func state(_ log: [EventEnvelope], adding events: [EventEnvelope]) -> LibraryState {
  LibraryState.replay(log + events)
}

@Suite("When entries are edited with commands")
struct EntryCommandTests {
  @Test("adding an entry writes one with a new ID, and trims its text", .scenario("entries-and-steps", "Added"))
  func addingAnEntry() throws {
    let events = try makeCommands().addEntry(taskID: TaskID("t1"), text: "  outline \n", isDone: false, log: log)

    let entries = state(log, adding: events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["outline"])
    #expect(entries.map(\.isDone) == [false])
  }

  @Test(
    "a blank text, negative minutes, a task that is not open and an entry that is not there are refused",
    .scenario("entries-and-steps", "Refused"))
  func refusals() throws {
    let commands = makeCommands()
    #expect(throws: CommandError.blankEntry) {
      try commands.addEntry(taskID: TaskID("t1"), text: "  ", log: log)
    }
    #expect(throws: CommandError.negativeMinutes) {
      try commands.addEntry(taskID: TaskID("t1"), text: "a", minutes: -1, log: log)
    }
    #expect(throws: CommandError.noOpenTask("t1")) {
      try commands.addEntry(taskID: TaskID("t1"), text: "a", log: log + [completed("t1")])
    }
    #expect(throws: CommandError.noEntry(EntryID("n9"))) {
      try commands.removeEntry(taskID: TaskID("t1"), entryID: EntryID("n9"), log: log)
    }
    #expect(throws: CommandError.noEntry(EntryID("n9"))) {
      try commands.setEntry(taskID: TaskID("t1"), entryID: EntryID("n9"), done: true, log: log)
    }
  }

  @Test("changing an entry replaces all of it, and changing nothing writes nothing")
  func changingAnEntry() throws {
    let held = log + [entrySet("n1", task: "t1", "outline", done: false, on: "2026-10-19", minutes: 10)]
    let commands = makeCommands()

    let ticked = try commands.setEntry(taskID: TaskID("t1"), entryID: EntryID("n1"), done: true, log: held)

    let entry = try #require(state(held, adding: ticked).entries(of: TaskID("t1")).first)
    #expect(entry.isDone == true)
    #expect(entry.date == date("2026-10-19"))
    #expect(entry.minutes == 10)
    let unchanged = TaskEntry(
      id: EntryID("n1"), text: "outline", isDone: false, date: date("2026-10-19"), minutes: 10)
    let same = try commands.updateEntry(taskID: TaskID("t1"), to: unchanged, log: held)
    #expect(same.isEmpty)
  }

  @Test(
    "ticking an entry with no times gives it the day and time it was ticked and no duration",
    .scenario("entries-and-steps", "Stamped"))
  func tickingStampsTheTime() throws {
    let held = log + [entrySet("n1", task: "t1", "outline", done: false)]

    let events = try makeCommands().setEntry(
      taskID: TaskID("t1"), entryID: EntryID("n1"), done: true, today: date("2026-10-19"), atMinute: 873, log: held)

    let entry = try #require(state(held, adding: events).entries(of: TaskID("t1")).first)
    #expect(entry.date == date("2026-10-19"))
    #expect(entry.start == 873)
    #expect(entry.minutes == 0)
  }

  @Test(
    "ticking an entry while the task has a block that day gives it the block's times",
    .scenario("entries-and-steps", "Takes the block's times"))
  func tickingInheritsTheBlock() throws {
    let held =
      log + [
        entrySet("n1", task: "t1", "outline", done: false, lamport: 2),
        taskBlockSet("b1", task: "t1", 840, 900, on: "2026-10-19", lamport: 3),
      ]

    let events = try makeCommands().setEntry(
      taskID: TaskID("t1"), entryID: EntryID("n1"), done: true, today: date("2026-10-19"), atMinute: 1000, log: held)

    let entry = try #require(state(held, adding: events).entries(of: TaskID("t1")).first)
    #expect(entry.start == 840)
    #expect(entry.minutes == 60)
  }

  @Test("ticking an entry that has times keeps them")
  func tickingKeepsTimes() throws {
    let held = log + [entrySet("n1", task: "t1", "outline", done: false, on: "2026-10-01", at: 600, minutes: 15)]

    let events = try makeCommands().setEntry(
      taskID: TaskID("t1"), entryID: EntryID("n1"), done: true, today: date("2026-10-19"), atMinute: 873, log: held)

    let entry = try #require(state(held, adding: events).entries(of: TaskID("t1")).first)
    #expect(
      entry
        == TaskEntry(
          id: EntryID("n1"), text: "outline", isDone: true, date: date("2026-10-01"), start: 600, minutes: 15))
  }

  @Test("unticking an entry clears its tick and its times", .scenario("entries-and-steps", "Unticked"))
  func untickingClearsTimes() throws {
    let held = log + [entrySet("n1", task: "t1", "outline", done: true, on: "2026-10-19", at: 600, minutes: 15)]

    let events = try makeCommands().setEntry(taskID: TaskID("t1"), entryID: EntryID("n1"), done: false, log: held)

    let entry = try #require(state(held, adding: events).entries(of: TaskID("t1")).first)
    #expect(entry == TaskEntry(id: EntryID("n1"), text: "outline", isDone: false))
  }

  @Test("removing an entry with no block writes one event")
  func removingAnEntry() throws {
    let held = log + [entrySet("n1", task: "t1", "outline")]

    let events = try makeCommands().removeEntry(taskID: TaskID("t1"), entryID: EntryID("n1"), log: held)

    #expect(events.map(\.payload) == [entryRemoved("n1", task: "t1").payload])
    #expect(state(held, adding: events).entries(of: TaskID("t1")).isEmpty)
  }

  private static let withBlocks =
    log + [
      entrySet("n1", task: "t1", "outline", done: true, on: "2026-10-19", lamport: 2),
      entrySet("n2", task: "t1", "draft", done: false, on: "2026-10-20", lamport: 3),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 4),
      blockTicked("b1", lamport: 5),
      taskBlockSet("b2", task: "t1", 600, 660, on: "2026-10-20", entry: "n1", lamport: 6),
      taskBlockSet("b3", task: "t1", 600, 660, on: "2026-10-21", entry: "n2", lamport: 7),
    ]

  @Test(
    "removing an entry removes the blocks for it, ticked or not, first, and leaves the other entries' blocks",
    .scenario("entries-and-steps", "Removed with its blocks"))
  func removingAnEntryWithBlocks() throws {
    let events = try makeCommands().removeEntry(
      taskID: TaskID("t1"), entryID: EntryID("n1"), log: Self.withBlocks)

    #expect(
      events.map(\.payload) == [
        blockRemoved("b1").payload, blockRemoved("b2").payload, entryRemoved("n1", task: "t1").payload,
      ])
    let after = state(Self.withBlocks, adding: events)
    #expect(after.blocks(of: TaskID("t1")).map(\.block.id) == [BlockID("b3")])
    #expect(after.entries(of: TaskID("t1")).map(\.text) == ["draft"])
  }

  @Test(
    "taking the removal back brings the entry and its blocks back",
    .scenario("entries-and-steps", "Removal undone"))
  func removalUndone() throws {
    let events = try makeCommands().removeEntry(
      taskID: TaskID("t1"), entryID: EntryID("n1"), log: Self.withBlocks)
    let before = LibraryState.replay(Self.withBlocks)
    let undo = try #require(before.undoStep(for: events.map(\.payload)))
    let backward = undo.backward.enumerated().map {
      EventEnvelope(
        id: EventID("undo-\($0)"), deviceID: DeviceID("mac"), lamport: 2000 + UInt64($0), payload: $1)
    }

    let undone = state(Self.withBlocks + events, adding: backward)

    #expect(undone.entries(of: TaskID("t1")) == before.entries(of: TaskID("t1")))
    #expect(Set(undone.blocks(of: TaskID("t1")).map(\.block.id)) == [BlockID("b1"), BlockID("b2"), BlockID("b3")])
    #expect(undone.block(BlockID("b1"))?.block.isDone == true)
  }
}

@Suite("When a command on entries is taken back")
struct EntryUndoStepTests {
  private let held =
    log + [
      modeSet("t1", .multiple, lamport: 2), entrySet("n1", task: "t1", "a", lamport: 3),
      entrySet("n2", task: "t1", "b", done: true, lamport: 4), entrySet("n3", task: "t1", "c", lamport: 5),
    ]

  private func step(_ events: [EventEnvelope]) -> UndoStep? {
    LibraryState.replay(held).undoStep(for: events.map(\.payload))
  }

  @Test("a new entry is undone by removing it")
  func newEntry() {
    #expect(step([entrySet("n4", task: "t1", "d")])?.backward == [entryRemoved("n4", task: "t1").payload])
  }

  @Test("a changed entry is undone by setting it as it was")
  func changedEntry() {
    #expect(
      step([entrySet("n2", task: "t1", "b2")])?.backward == [entrySet("n2", task: "t1", "b", done: true).payload])
  }

  @Test("an entry with a start time is undone by setting it back with that start time")
  func changedEntryKeepsStart() {
    let timed =
      log + [
        modeSet("t1", .multiple, lamport: 2),
        entrySet("n1", task: "t1", "a", done: true, on: "2026-10-19", at: 600, minutes: 5, lamport: 3),
      ]

    let undo = LibraryState.replay(timed).undoStep(for: [entrySet("n1", task: "t1", "a2").payload])

    #expect(
      undo?.backward == [entrySet("n1", task: "t1", "a", done: true, on: "2026-10-19", at: 600, minutes: 5).payload])
  }

  @Test("a removed entry comes back in the place it had")
  func removedEntry() {
    #expect(
      step([entryRemoved("n2", task: "t1")])?.backward == [
        entrySet("n2", task: "t1", "b", done: true, position: 1).payload
      ])
  }
}
