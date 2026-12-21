import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")

private let series = [
  captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
  entrySet("n1", task: "s1", "morning", done: false, lamport: 3),
  entrySet("n2", task: "s1", "evening", done: false, lamport: 4),
  taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
  taskBlockSet("b2", task: "s1", 1080, 1140, on: "2026-10-20", entry: "n2", lamport: 6),
]

private let steps = [
  captured("t1", "plan the trip", lamport: 1), modeSet("t1", .multiple, lamport: 2),
  entrySet("n1", task: "t1", "book flights", done: false, lamport: 3),
  entrySet("n2", task: "t1", "book hotel", done: false, lamport: 4),
  taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
]

private let standalone = [
  captured("p1", "write", lamport: 1), scheduled("p1", on: "2026-10-19", lamport: 2),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 3),
]

@Suite("When a block of a series or of a task in steps is ticked")
struct TickBlockMirrorsEntryTests {
  @Test(
    "it ticks the block and its entry, dated the block's own day",
    .scenario("entries-and-steps", "A tick goes both ways"))
  func ticksBlockAndEntryOnTheBlocksDay() throws {
    let events = try makeCommands().tickBlock(BlockID("b2"), isDone: true, log: series)

    let state = LibraryState.replay(series + events)
    #expect(state.block(BlockID("b2"))?.block.isDone == true)
    #expect(
      state.entries(of: TaskID("s1")).last
        == TaskEntry(id: EntryID("n2"), text: "evening", isDone: true, date: tuesday, start: 1080, minutes: 60))
  }

  @Test(
    "ticking it twice ticks then unticks it, and the number of entries never changes",
    .scenario("entries-and-steps", "Ticked twice"))
  func tickingTwiceToggles() throws {
    let commands = makeCommands()
    let ticked = try commands.tickBlock(BlockID("b1"), isDone: true, log: series)
    let unticked = try commands.tickBlock(BlockID("b1"), isDone: false, log: series + ticked)

    let state = LibraryState.replay(series + ticked + unticked)
    #expect(state.block(BlockID("b1"))?.block.isDone == false)
    #expect(state.entries(of: TaskID("s1")).map(\.isDone) == [false, false])
    #expect(state.entries(of: TaskID("s1")).count == 2)
  }

  @Test("a task in steps has its step ticked too and stays open")
  func stepsTickTheStep() throws {
    let events = try makeCommands().tickBlock(BlockID("b1"), isDone: true, log: steps)

    let state = LibraryState.replay(steps + events)
    #expect(state.entries(of: TaskID("t1")).map(\.isDone) == [true, false])
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test(
    "a block that is for no entry makes a ticked dash when it is ticked, and unticking leaves the one entry",
    .scenario("entries-and-steps", "A standalone block"), .scenario("entries-and-steps", "Ticked twice"))
  func standaloneBlockMakesADash() throws {
    let commands = makeCommands()
    let events = try commands.tickBlock(BlockID("b1"), isDone: true, log: standalone)

    let state = LibraryState.replay(standalone + events)
    #expect(state.block(BlockID("b1"))?.block.isDone == true)
    let entry = try #require(state.entries(of: TaskID("p1")).first)
    #expect(entry.text == "-")
    #expect(entry.isDone == true)
    #expect(state.block(BlockID("b1"))?.block.entryID == entry.id)

    let undone = try commands.tickBlock(BlockID("b1"), isDone: false, log: standalone + events)
    let after = LibraryState.replay(standalone + events + undone)
    #expect(after.block(BlockID("b1"))?.block.isDone == false)
    #expect(after.entries(of: TaskID("p1")).map(\.isDone) == [false])
  }

  @Test("a block whose entry is ticked already writes only the tick of the block")
  func entryTickedAlready() throws {
    let log = series + [entrySet("n1", task: "s1", "morning", done: true, on: "2026-10-19", at: 540, minutes: 60)]

    let events = try makeCommands().tickBlock(BlockID("b1"), isDone: true, log: log)

    #expect(events.count == 1)
    #expect(LibraryState.replay(log + events).block(BlockID("b1"))?.block.isDone == true)
  }
}

@Suite("When an entry that has a block is ticked in the Entries list")
struct TickEntryMirrorsBlockTests {
  @Test("ticking it ticks its block and takes the block's day, start and length")
  func ticksTheBlock() throws {
    let events = try makeCommands().setEntry(
      taskID: TaskID("s1"), entryID: EntryID("n2"), done: true, today: monday, atMinute: 700, log: series)

    let state = LibraryState.replay(series + events)
    #expect(state.block(BlockID("b2"))?.block.isDone == true)
    #expect(
      state.entries(of: TaskID("s1")).last
        == TaskEntry(id: EntryID("n2"), text: "evening", isDone: true, date: tuesday, start: 1080, minutes: 60))
  }

  @Test("unticking it unticks its block")
  func unticksTheBlock() throws {
    let commands = makeCommands()
    let ticked = try commands.setEntry(
      taskID: TaskID("s1"), entryID: EntryID("n1"), done: true, today: monday, atMinute: 700, log: series)
    let unticked = try commands.setEntry(
      taskID: TaskID("s1"), entryID: EntryID("n1"), done: false, today: monday, atMinute: 700, log: series + ticked)

    let state = LibraryState.replay(series + ticked + unticked)
    #expect(state.block(BlockID("b1"))?.block.isDone == false)
    #expect(state.entries(of: TaskID("s1")).first?.isDone == false)
  }

  @Test("a plain log entry does not take the times of a block that belongs to another entry")
  func plainEntryLeavesBlocksAlone() throws {
    let log = series + [entrySet("n3", task: "s1", "watered the fern", done: false, lamport: 7)]

    let events = try makeCommands().setEntry(
      taskID: TaskID("s1"), entryID: EntryID("n3"), done: true, today: monday, atMinute: 700, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.entries(of: TaskID("s1")).last?.start == 700)
    #expect(state.block(BlockID("b1"))?.block.isDone == false)
  }

  @Test("the entry of a standalone task still takes the times of its block that day")
  func standaloneEntryTakesBlockTimes() throws {
    let log = standalone + [entrySet("n1", task: "p1", "first draft", done: false, lamport: 4)]

    let events = try makeCommands().setEntry(
      taskID: TaskID("p1"), entryID: EntryID("n1"), done: true, today: monday, atMinute: 700, log: log)

    #expect(LibraryState.replay(log + events).entries(of: TaskID("p1")).first?.start == 540)
  }
}

@Suite("When a block of a task in steps or of a series is taken off the Hour grid")
struct RemoveBlockEntryTests {
  @Test(
    "the entry made for it, still called a dash and not ticked, goes with it",
    .scenario("entries-and-steps", "A removed block"))
  func placeholderEntryGoesWithTheBlock() throws {
    let commands = makeCommands()
    let log = [captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2)]
    let added = try commands.addBlock(forTask: TaskID("s1"), on: monday, start: 540, end: 600, log: log)
    let blockID = try #require(LibraryState.replay(log + added).blocks(of: TaskID("s1")).first?.block.id)

    let removed = try commands.removeBlock(blockID, log: log + added)

    let state = LibraryState.replay(log + added + removed)
    #expect(state.blocks(of: TaskID("s1")).isEmpty)
    #expect(state.entries(of: TaskID("s1")).isEmpty)
  }

  @Test("an entry the user wrote stays, with no block", .scenario("entries-and-steps", "A removed block"))
  func writtenEntryStays() throws {
    let removed = try makeCommands().removeBlock(BlockID("b1"), log: series)

    let state = LibraryState.replay(series + removed)
    #expect(state.blocks(of: TaskID("s1")).map(\.block.id) == [BlockID("b2")])
    #expect(state.entries(of: TaskID("s1")).map(\.text) == ["morning", "evening"])
  }

  @Test("a ticked entry stays as history")
  func tickedEntryStays() throws {
    let commands = makeCommands()
    let ticked = try commands.tickBlock(BlockID("b1"), isDone: true, log: series)

    let removed = try commands.removeBlock(BlockID("b1"), log: series + ticked)

    let state = LibraryState.replay(series + ticked + removed)
    #expect(state.entries(of: TaskID("s1")).first?.isDone == true)
  }
}

@Suite("When a Series or a task in steps is finished")
struct FinishTaskTests {
  @Test("a repeating multiple task is completed, its entries not ticked dropped, with no entry made and no copy of it")
  func seriesIsCompleted() throws {
    let log = series + [repeatSet("s1", RepeatRule(every: 1, unit: .week), lamport: 7)]

    let events = try makeCommands().finish(taskID: TaskID("s1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("s1")])
    #expect(state.context(.default).openTasks.isEmpty)
    #expect(state.entries(of: TaskID("s1")).isEmpty)
  }

  @Test("a task in steps is completed and the steps not ticked are dropped")
  func stepsAreDropped() throws {
    let commands = makeCommands()
    let ticked = try commands.tickBlock(BlockID("b1"), isDone: true, log: steps)

    let events = try commands.finish(taskID: TaskID("t1"), today: monday, log: steps + ticked)

    let state = LibraryState.replay(steps + ticked + events)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["book flights"])
  }

  @Test("the Finished outcome of a block of a series completes the series too")
  func finishedOutcomeOnASeries() throws {
    let events = try makeCommands().completeBlock(BlockID("b1"), as: .finished, log: series)

    let state = LibraryState.replay(series + events)
    #expect(state.block(BlockID("b1"))?.block.isDone == true)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("s1")])
  }
}

@Suite("When a task is given a second block")
struct SecondBlockTests {
  @Test("it is allowed while the task has an open block", .scenario("blocks", "A second open block"))
  func secondOpenBlockIsAllowed() throws {
    let events = try makeCommands().addBlock(forTask: TaskID("p1"), on: monday, start: 600, end: 660, log: standalone)

    #expect(LibraryState.replay(standalone + events).blocks(of: TaskID("p1")).count == 2)
  }
}
