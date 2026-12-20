import LuthorDomain
import LuthorTestSupport
import Testing

private let base = [captured("t1", "Write report", lamport: 1)]

private func state(_ events: [EventEnvelope]) -> LibraryState {
  LibraryState.replay(base + events)
}

@Suite("When a task is given a mode")
struct TaskModeReducerTests {
  @Test("a task is standalone until it is given a mode", .scenario("entries-and-steps", "Standalone to begin with"))
  func standaloneToBeginWith() {
    #expect(state([]).mode(of: TaskID("t1")) == .standalone)
  }

  @Test("the mode set last wins, in any arrival order", .scenario("entries-and-steps", "The last mode wins"))
  func lastModeWins() {
    let events = [modeSet("t1", .multiple, lamport: 2), modeSet("t1", .multiple, lamport: 3)]

    #expect(state(events).mode(of: TaskID("t1")) == .multiple)
    #expect(state(events.reversed()).mode(of: TaskID("t1")) == .multiple)
  }

  @Test("a mode for a task that does not exist is set aside")
  func modeOfAMissingTask() {
    let replayed = state([modeSet("nope", .multiple)])

    #expect(replayed.ignoredEvents[.itemMissing] == 1)
  }

  @Test("changing the mode leaves the entries alone", .scenario("entries-and-steps", "Entries stay"))
  func modeLeavesEntries() {
    let events = [entrySet("n1", task: "t1", "outline", lamport: 2), modeSet("t1", .multiple, lamport: 3)]

    #expect(state(events).entries(of: TaskID("t1")).map(\.text) == ["outline"])
  }
}

@Suite("When entries are added to a task")
struct EntryReducerTests {
  @Test("they come in the order they were written, and each keeps its tick, day and minutes")
  func entriesInOrder() {
    let events = [
      entrySet("n1", task: "t1", "outline", done: false, lamport: 2),
      entrySet("n2", task: "t1", "monthly numbers", on: "2026-10-19", minutes: 45, lamport: 3),
    ]

    let entries = state(events).entries(of: TaskID("t1"))

    #expect(entries.map(\.text) == ["outline", "monthly numbers"])
    #expect(entries.map(\.isDone) == [false, nil])
    #expect(entries[1].date == date("2026-10-19"))
    #expect(entries[1].minutes == 45)
  }

  @Test("an entry keeps the start time it was written with")
  func startIsKept() {
    let events = [entrySet("n1", task: "t1", "call", done: true, on: "2026-10-19", at: 873, minutes: 30, lamport: 2)]

    #expect(state(events).entries(of: TaskID("t1")).first?.start == 873)
  }

  @Test("an entry with a start time below zero is set aside")
  func startOutsideTheDay() {
    let events = [
      entrySet("n1", task: "t1", "call", at: -5, lamport: 2), entrySet("n2", task: "t1", "x", at: -1, lamport: 3),
    ]

    #expect(state(events).entries(of: TaskID("t1")).isEmpty)
  }

  @Test(
    "entries written by two devices at once all stay, in the same order whatever order they arrive in",
    .scenario("entries-and-steps", "Two devices at once"))
  func twoDevicesAtOnce() {
    let events = [
      entrySet("n1", task: "t1", "from desk", device: "desk", lamport: 2),
      entrySet("n2", task: "t1", "from laptop", device: "laptop", lamport: 2),
    ]

    let forward = state(events).entries(of: TaskID("t1"))
    let backward = state(events.reversed()).entries(of: TaskID("t1"))

    #expect(Set(forward.map(\.text)) == ["from desk", "from laptop"])
    #expect(forward == backward)
  }

  @Test("setting an entry again changes all of it and keeps its place", .scenario("entries-and-steps", "Changed"))
  func settingAgainChangesAll() {
    let events = [
      entrySet("n1", task: "t1", "outline", done: true, on: "2026-10-19", minutes: 10, lamport: 2),
      entrySet("n2", task: "t1", "draft", lamport: 3),
      entrySet("n1", task: "t1", "outline v2", lamport: 4),
    ]

    let entries = state(events).entries(of: TaskID("t1"))

    #expect(entries.map(\.text) == ["outline v2", "draft"])
    #expect(entries[0].isDone == nil)
    #expect(entries[0].date == nil)
    #expect(entries[0].minutes == nil)
  }

  @Test("a new entry with a position goes there, clamped to the list")
  func positionedEntry() {
    let events = [
      entrySet("n1", task: "t1", "a", lamport: 2), entrySet("n2", task: "t1", "b", lamport: 3),
      entrySet("n3", task: "t1", "c", position: 1, lamport: 4),
      entrySet("n4", task: "t1", "d", position: 99, lamport: 5),
    ]

    #expect(state(events).entries(of: TaskID("t1")).map(\.text) == ["a", "c", "b", "d"])
  }

  @Test(
    "removing an entry takes it off, and one that is not there is set aside", .scenario("entries-and-steps", "Removed"))
  func removing() {
    let events = [
      entrySet("n1", task: "t1", "a", lamport: 2), entrySet("n2", task: "t1", "b", lamport: 3),
      entryRemoved("n1", task: "t1", lamport: 4), entryRemoved("nope", task: "t1", lamport: 5),
    ]

    let replayed = state(events)

    #expect(replayed.entries(of: TaskID("t1")).map(\.text) == ["b"])
    #expect(replayed.ignoredEvents[.itemMissing] == 1)
  }

  @Test("an entry with blank text or negative minutes is set aside")
  func invalidEntries() {
    let events = [
      entrySet("n1", task: "t1", "  ", lamport: 2), entrySet("n2", task: "t1", "ok", minutes: -5, lamport: 3),
    ]

    let replayed = state(events)

    #expect(replayed.entries(of: TaskID("t1")).isEmpty)
    #expect(replayed.ignoredEvents[.invalidPlacement] == 2)
  }

  @Test("an entry for a task that does not exist is set aside")
  func entryOfAMissingTask() {
    #expect(state([entrySet("n1", task: "nope", "a")]).ignoredEvents[.itemMissing] == 1)
  }

  @Test("a task that is completed keeps its entries", .scenario("entries-and-steps", "A completed task"))
  func completedKeepsEntries() {
    let events = [entrySet("n1", task: "t1", "a", lamport: 2), completed("t1", on: "2026-10-19", lamport: 3)]

    #expect(state(events).entries(of: TaskID("t1")).map(\.text) == ["a"])
  }

  @Test("a task that is deleted takes its entries with it", .scenario("entries-and-steps", "Deleted"))
  func deletedTakesEntries() {
    let events = [entrySet("n1", task: "t1", "a", lamport: 2), taskDeleted("t1", lamport: 3)]

    #expect(state(events).entries(of: TaskID("t1")).isEmpty)
  }
}

@Suite("When a task with entries is copied")
struct EntryCopyReducerTests {
  private let source = [
    modeSet("t1", .multiple, lamport: 2), entrySet("n1", task: "t1", "outline", done: true, lamport: 3),
    entrySet("n2", task: "t1", "monthly", on: "2026-10-19", at: 600, minutes: 30, lamport: 4),
  ]

  @Test(
    "a duplicate has the mode and copies of the entries as they are, with IDs of their own",
    .scenario("entries-and-steps", "Duplicated"))
  func duplicateCopiesEntries() {
    let replayed = state(source + [duplicated("t1", as: "t2", lamport: 5)])

    #expect(replayed.mode(of: TaskID("t2")) == .multiple)
    let copied = replayed.entries(of: TaskID("t2"))
    #expect(copied.map(\.text) == ["outline", "monthly"])
    #expect(copied.map(\.isDone) == [true, nil])
    #expect(copied[1].date == date("2026-10-19"))
    #expect(copied[1].minutes == 30)
    #expect(copied[1].start == 600)
    #expect(Set(copied.map(\.id)).isDisjoint(with: replayed.entries(of: TaskID("t1")).map(\.id)))
    #expect(replayed.entries(of: TaskID("t1")).map(\.text) == ["outline", "monthly"])
  }

  @Test("the next of a repeat has the mode and the steps unticked, with no day or minutes")
  func repeatStartsAfresh() {
    let events =
      source + [
        repeatSet("t1", RepeatRule(every: 1, unit: .week), lamport: 5),
        completed("t1", on: "2026-10-19", lamport: 6), recurred("t1", as: "t2", due: "2026-10-26", lamport: 7),
      ]

    let replayed = state(events)

    #expect(replayed.mode(of: TaskID("t2")) == .multiple)
    let next = replayed.entries(of: TaskID("t2"))
    #expect(next.map(\.text) == ["outline", "monthly"])
    #expect(next.map(\.isDone) == [false, nil])
    #expect(next[1].date == nil)
    #expect(next[1].minutes == nil)
    #expect(next[1].start == nil)
  }
}
