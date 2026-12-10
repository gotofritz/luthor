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
  @Test("setting the mode writes one event, and the mode it already has writes nothing")
  func settingTheMode() throws {
    let events = try makeCommands().setMode(taskID: TaskID("t1"), to: .series, log: log)

    #expect(events.map(\.payload) == [modeSet("t1", .series).payload])
    let again = try makeCommands().setMode(taskID: TaskID("t1"), to: .series, log: log + events)
    #expect(again.isEmpty)
  }

  @Test("adding an entry writes one with a new ID, and trims its text")
  func addingAnEntry() throws {
    let events = try makeCommands().addEntry(taskID: TaskID("t1"), text: "  outline \n", isDone: false, log: log)

    let entries = state(log, adding: events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["outline"])
    #expect(entries.map(\.isDone) == [false])
  }

  @Test("a blank text, negative minutes, a task that is not open and an entry that is not there are refused")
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

  @Test("removing an entry writes one event")
  func removingAnEntry() throws {
    let held = log + [entrySet("n1", task: "t1", "outline")]

    let events = try makeCommands().removeEntry(taskID: TaskID("t1"), entryID: EntryID("n1"), log: held)

    #expect(events.map(\.payload) == [entryRemoved("n1", task: "t1").payload])
    #expect(state(held, adding: events).entries(of: TaskID("t1")).isEmpty)
  }
}

@Suite("When a command on entries is taken back")
struct EntryUndoStepTests {
  private let held =
    log + [
      modeSet("t1", .steps, lamport: 2), entrySet("n1", task: "t1", "a", lamport: 3),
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

  @Test("a removed entry comes back in the place it had")
  func removedEntry() {
    #expect(
      step([entryRemoved("n2", task: "t1")])?.backward == [
        entrySet("n2", task: "t1", "b", done: true, position: 1).payload
      ])
  }

  @Test("a mode is undone by setting the mode it had")
  func modeChange() {
    #expect(step([modeSet("t1", .series)])?.backward == [modeSet("t1", .steps).payload])
  }
}
