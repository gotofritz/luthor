import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let trip = [
  captured("t1", "plan the trip", lamport: 1),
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
  @Test(
    "it takes the first step that is not ticked and has no block",
    .scenario("entries-and-steps", "A block takes the first free step"))
  func takesTheFirstFreeStep() throws {
    let log = trip + [entrySet("n0", task: "t1", "decide where", done: true, position: 0, lamport: 5)]
    let commands = makeCommands()

    let first = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 540, end: 600, log: log)
    let second = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 660, log: log + first)

    let state = LibraryState.replay(log + first + second)
    #expect(state.blocks(of: TaskID("t1"), on: monday).map(\.entryID) == [EntryID("n1"), EntryID("n2")])
  }

  @Test(
    "with no free step it is for none, and ticking it makes a dash", .scenario("entries-and-steps", "A dash is made"))
  func makesANewStep() throws {
    let log = trip
    let commands = makeCommands()
    let one = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 540, end: 600, log: log)
    let two = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 660, log: log + one)
    let three = try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 660, end: 720, log: log + one + two)

    let state = LibraryState.replay(log + one + two + three)
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["book flights", "book hotel"])
    #expect(state.blocks(of: TaskID("t1"), on: monday).map(\.entryID) == [EntryID("n1"), EntryID("n2"), nil])

    let ticked = try commands.tickBlock(
      state.blocks(of: TaskID("t1"), on: monday)[2].id, isDone: true, log: log + one + two + three)
    let after = LibraryState.replay(log + one + two + three + ticked).entries(of: TaskID("t1"))
    #expect(after.map(\.text) == ["book flights", "book hotel", "-"])
    #expect(after.last?.isDone == true)
  }

  @Test("a task with no entries, planned by its block, has the dash the plan made and the block is for it")
  func theBlockTakesThePlanEntry() throws {
    let plain = [captured("p1", "write", lamport: 1)]

    let plainBlock = try makeCommands().addBlock(forTask: TaskID("p1"), on: monday, start: 540, end: 600, log: plain)

    let state = LibraryState.replay(plain + plainBlock)
    #expect(state.entries(of: TaskID("p1")).map(\.text) == ["-"])
    #expect(state.blocks(of: TaskID("p1"), on: monday).map(\.entryID) == state.entries(of: TaskID("p1")).map(\.id))
  }
}

@Suite("When a block of a task with steps is ticked")
struct BlockStepTickTests {
  private let blocked =
    trip + [
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
      taskBlockSet("b2", task: "t1", 600, 660, on: "2026-10-19", entry: "n2", lamport: 6),
    ]

  @Test(
    "Done for now ticks the block and its step with the block's day, start and length, and leaves the task open",
    .scenario("entries-and-steps", "Done for now"))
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

  @Test("Finished also completes the task and drops the steps not ticked", .scenario("entries-and-steps", "Finished"))
  func finished() throws {
    let events = try makeCommands().completeBlock(BlockID("b1"), as: .finished, log: blocked)

    let state = LibraryState.replay(blocked + events)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["book flights"])
    #expect(state.block(BlockID("b2"))?.block.entryID == EntryID("n2"))
  }

  @Test(
    "the block of the last open entry, or of a task with no entry, is Done for now: the task stays open",
    .scenario("entries-and-steps", "The default"))
  func defaultOutcome() throws {
    let commands = makeCommands()
    let afterFirst = blocked + (try commands.confirmBlock(BlockID("b1"), log: blocked))
    let afterLast = afterFirst + (try commands.confirmBlock(BlockID("b2"), log: afterFirst))
    #expect(LibraryState.replay(afterLast).context(.default).openTasks.map(\.id) == [TaskID("t1")])
    #expect(LibraryState.replay(afterLast).entries(of: TaskID("t1")).map(\.isDone) == [true, true])

    let single = [
      captured("t9", "write", lamport: 1), taskBlockSet("b9", task: "t9", 540, 600, on: "2026-10-19", lamport: 2),
    ]
    let done = single + (try makeCommands().confirmBlock(BlockID("b9"), log: single))
    #expect(LibraryState.replay(done).context(.default).openTasks.map(\.id) == [TaskID("t9")])
  }

  @Test("a block with no step logs a ticked step of its own")
  func aBlockWithNoStep() throws {
    let log = trip + [taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 5)]

    let events = try makeCommands().completeBlock(BlockID("b1"), as: .doneForNow, log: log)

    let entries = LibraryState.replay(log + events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["book flights", "book hotel", "-"])
    #expect(
      entries.last
        == TaskEntry(id: entries.last!.id, text: "-", isDone: true, date: monday, start: 540, minutes: 60))
  }

  @Test("Log Done with a block for an occurrence ticks that occurrence instead of adding one")
  func logDoneTicksItsOccurrence() throws {
    let series = [captured("s1", "water plants", lamport: 1)]
    let commands = makeCommands()
    let blocked = try commands.addBlock(forTask: TaskID("s1"), on: monday, start: 540, end: 570, log: series)

    let done = try commands.logDone(taskID: TaskID("s1"), today: monday, atMinute: 900, log: series + blocked)

    let entries = LibraryState.replay(series + blocked + done).entries(of: TaskID("s1"))
    #expect(entries.map(\.text) == ["Done"])
    #expect(entries.map(\.isDone) == [true])
    #expect(entries.map(\.start) == [540])
    #expect(LibraryState.replay(series + blocked + done).blocks(of: TaskID("s1")).map(\.block.isDone) == [true])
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

@Suite("When a task is split into steps")
struct SplitIntoStepsTests {
  private let plain = [
    captured("t1", "write report", lamport: 1), taskBlockSet("b1", task: "t1", 540, 660, on: "2026-10-19", lamport: 2),
  ]

  @Test("a standalone task becomes one task in steps mode with two steps and a block for each, and no copy")
  func standaloneBecomesTwoSteps() throws {
    let events = try makeCommands().splitIntoSteps(
      taskID: TaskID("t1"), on: monday, first: DayHours(start: 540, end: 600), second: DayHours(start: 600, end: 660),
      keeping: BlockID("b1"), log: plain)

    let state = LibraryState.replay(plain + events)
    let entries = state.entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["Step 1", "Step 2"])
    let blocks = state.blocks(of: TaskID("t1"), on: monday)
    #expect(blocks.map(\.start) == [540, 600])
    #expect(blocks.map(\.end) == [600, 660])
    #expect(blocks.map(\.entryID) == entries.map(\.id))
    #expect(blocks.first?.id == BlockID("b1"))
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test("deferring the second part leaves a step with no block")
  func deferredPartHasNoBlock() throws {
    let events = try makeCommands().splitIntoSteps(
      taskID: TaskID("t1"), on: monday, first: DayHours(start: 540, end: 600), second: nil, keeping: BlockID("b1"),
      log: plain)

    let state = LibraryState.replay(plain + events)
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["Step 1", "Step 2"])
    #expect(state.blocks(of: TaskID("t1"), on: monday).count == 1)
  }

  @Test("a task that has steps gets the new one right after the step of the block")
  func newStepGoesAfterTheBlocksStep() throws {
    let log = trip + [taskBlockSet("b1", task: "t1", 540, 660, on: "2026-10-19", entry: "n1", lamport: 5)]

    let events = try makeCommands().splitIntoSteps(
      taskID: TaskID("t1"), on: monday, first: DayHours(start: 540, end: 600), second: DayHours(start: 600, end: 660),
      keeping: BlockID("b1"), log: log)

    let state = LibraryState.replay(log + events)
    let entries = state.entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["book flights", "-", "book hotel"])
    #expect(state.blocks(of: TaskID("t1"), on: monday).map(\.entryID) == [EntryID("n1"), entries[1].id])
  }

  @Test("a task with no block yet is put on the day, and a task with a repeat rule is not split")
  func noBlockAndSeries() throws {
    let bare = [captured("t1", "write report", lamport: 1)]
    let events = try makeCommands().splitIntoSteps(
      taskID: TaskID("t1"), on: monday, first: DayHours(start: 540, end: 600), second: DayHours(start: 600, end: 660),
      log: bare)
    let state = LibraryState.replay(bare + events)
    #expect(state.blocks(of: TaskID("t1"), on: monday).count == 2)
    #expect(state.scheduledDate(of: TaskID("t1")) == monday)

    let series = bare + [repeatSet("t1", RepeatRule(every: 1, unit: .week), lamport: 2)]
    #expect(
      try makeCommands().splitIntoSteps(
        taskID: TaskID("t1"), on: monday, first: DayHours(start: 540, end: 600), second: nil, log: series
      ).isEmpty)
  }
}
