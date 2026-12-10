import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let trip = [
  captured("t1", "plan the trip", lamport: 1), modeSet("t1", .steps, lamport: 2),
  entrySet("n1", task: "t1", "book flights", done: false, lamport: 3),
  entrySet("n2", task: "t1", "book hotel", done: false, lamport: 4),
]

@Suite("When a block points at a step")
struct BlockStepReducerTests {
  @Test("the block keeps the step it was set with")
  func theBlockKeepsItsStep() throws {
    let log = trip + [taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n2", lamport: 5)]

    #expect(LibraryState.replay(log).block(BlockID("b1"))?.block.entryID == EntryID("n2"))
  }

  @Test("changing its times, ticking it and undoing its removal keep the step")
  func timesTickAndUndoKeepTheStep() throws {
    let log = trip + [taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n2", lamport: 5)]
    let commands = makeCommands()

    let moved = try commands.updateBlock(BlockID("b1"), title: "", start: 600, end: 660, log: log)
    #expect(LibraryState.replay(log + moved).block(BlockID("b1"))?.block.entryID == EntryID("n2"))

    let step = LibraryState.replay(log).undoStep(for: [.blockRemoved(BlockRemoved(blockID: BlockID("b1")))])
    let restored = LibraryState.replay(log + [blockRemovedEnvelope("b1")] + envelopes(step?.backward ?? [], from: 8))
    #expect(restored.block(BlockID("b1"))?.block.entryID == EntryID("n2"))
  }
}

@Suite("When a block is put on the day for a task with steps")
struct BlockStepAttachTests {
  @Test("it takes the first step that is not ticked and has no block")
  func takesTheFirstFreeStep() throws {
    let log = trip + [entrySet("n0", task: "t1", "decide where", done: true, position: 0, lamport: 5)]
    let commands = makeCommands()

    let first = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 540, end: 600, log: log)
    let second = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 660, log: log + first)

    let state = LibraryState.replay(log + first + second)
    #expect(state.blocks(of: TaskID("t1"), on: monday).map(\.entryID) == [EntryID("n1"), EntryID("n2")])
  }

  @Test("with no free step it makes one called New Step")
  func makesANewStep() throws {
    let log = trip
    let commands = makeCommands()
    let one = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 540, end: 600, log: log)
    let two = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 660, log: log + one)
    let three = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 660, end: 720, log: log + one + two)

    let state = LibraryState.replay(log + one + two + three)
    let entries = state.entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["book flights", "book hotel", "New Step"])
    #expect(entries.map(\.isDone) == [false, false, false])
    #expect(state.blocks(of: TaskID("t1"), on: monday).last?.entryID == entries.last?.id)
  }

  @Test("a series gets an entry called New instance, and a standalone task none")
  func seriesAndStandalone() throws {
    let series = [captured("s1", "water plants", lamport: 1), modeSet("s1", .series, lamport: 2)]
    let plain = [captured("p1", "write", lamport: 1)]

    let seriesBlock = try makeCommands().addBlock(forTask: TaskID("s1"), on: monday, start: 540, end: 600, log: series)
    let plainBlock = try makeCommands().addBlock(forTask: TaskID("p1"), on: monday, start: 540, end: 600, log: plain)

    #expect(LibraryState.replay(series + seriesBlock).entries(of: TaskID("s1")).map(\.text) == ["New instance"])
    #expect(LibraryState.replay(plain + plainBlock).entries(of: TaskID("p1")).isEmpty)
    #expect(LibraryState.replay(plain + plainBlock).blocks(of: TaskID("p1"), on: monday).map(\.entryID) == [nil])
  }
}

@Suite("When a block of a task with steps is ticked")
struct BlockStepTickTests {
  private let blocked =
    trip + [
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
      taskBlockSet("b2", task: "t1", 600, 660, on: "2026-10-19", entry: "n2", lamport: 6),
    ]

  @Test("Done for now ticks the block and its step with the block's day, start and length, and leaves the task open")
  func doneForNow() throws {
    let events = try makeCommands().completeBlock(BlockID("b1"), as: .doneForNow, log: blocked)

    let state = LibraryState.replay(blocked + events)
    #expect(state.block(BlockID("b1"))?.block.isDone == true)
    #expect(
      state.entries(of: TaskID("t1")).first
        == TaskEntry(id: EntryID("n1"), text: "book flights", isDone: true, date: monday, start: 540, minutes: 60))
    #expect(state.entries(of: TaskID("t1")).last?.isDone == false)
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test("Finished also completes the task and drops the steps not ticked")
  func finished() throws {
    let events = try makeCommands().completeBlock(BlockID("b1"), as: .finished, log: blocked)

    let state = LibraryState.replay(blocked + events)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["book flights"])
    #expect(state.block(BlockID("b2"))?.block.entryID == EntryID("n2"))
  }

  @Test("the default outcome is Done for now, and Finished for the last open step")
  func defaultOutcome() throws {
    #expect(LibraryState.replay(blocked).defaultOutcome(ofBlock: BlockID("b1")) == .doneForNow)
    let afterFirst = blocked + (try makeCommands().completeBlock(BlockID("b1"), as: .doneForNow, log: blocked))
    #expect(LibraryState.replay(afterFirst).defaultOutcome(ofBlock: BlockID("b2")) == .finished)
  }

  @Test("a block with no step logs a ticked step of its own")
  func aBlockWithNoStep() throws {
    let log = trip + [taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 5)]

    let events = try makeCommands().completeBlock(BlockID("b1"), as: .doneForNow, log: log)

    let entries = LibraryState.replay(log + events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["book flights", "book hotel", "New Step"])
    #expect(
      entries.last
        == TaskEntry(id: entries.last!.id, text: "New Step", isDone: true, date: monday, start: 540, minutes: 60))
  }

  @Test("finishing a series with a block for an occurrence ticks that occurrence instead of adding one")
  func seriesTicksItsOccurrence() throws {
    let series = [captured("s1", "water plants", lamport: 1), modeSet("s1", .series, lamport: 2)]
    let commands = makeCommands()
    let blocked = try commands.addBlock(forTask: TaskID("s1"), on: monday, start: 540, end: 570, log: series)

    let done = try commands.complete(taskID: TaskID("s1"), today: monday, atMinute: 900, log: series + blocked)

    let entries = LibraryState.replay(series + blocked + done).entries(of: TaskID("s1"))
    #expect(entries.map(\.text) == ["New instance"])
    #expect(entries.map(\.isDone) == [true])
    #expect(entries.map(\.start) == [540])
  }
}

private func blockRemovedEnvelope(_ block: String) -> EventEnvelope {
  EventEnvelope(
    id: EventID("rm-\(block)"), deviceID: DeviceID("mac"), lamport: 7,
    payload: .blockRemoved(BlockRemoved(blockID: BlockID(block))))
}

private func envelopes(_ payloads: [EventPayload], from lamport: UInt64) -> [EventEnvelope] {
  payloads.enumerated().map { index, payload in
    EventEnvelope(
      id: EventID("undo-\(index)"), deviceID: DeviceID("mac"), lamport: lamport + UInt64(index), payload: payload)
  }
}
