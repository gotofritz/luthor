import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")

/// A series with its morning block ticked, and the entry of that block ticked with the block's times.
private let seriesTicked = [
  captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
  entrySet("n1", task: "s1", "morning", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
  entrySet("n2", task: "s1", "evening", done: false, lamport: 4),
  taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
  taskBlockSet("b2", task: "s1", 1080, 1140, on: "2026-10-19", entry: "n2", lamport: 6),
  blockTicked("b1", lamport: 7),
]

private let stepsTicked = [
  captured("t1", "plan the trip", lamport: 1), modeSet("t1", .multiple, lamport: 2),
  entrySet("n1", task: "t1", "book flights", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
  entrySet("n2", task: "t1", "book hotel", done: false, lamport: 4),
  taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
  blockTicked("b1", lamport: 6),
]

private let completedStandalone = [
  captured("p1", "write report", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  blockTicked("b1", lamport: 5), completed("p1", on: "2026-10-19", lamport: 6),
]

@Suite("When the times of a finished block change")
struct UpdateFinishedBlockTests {
  @Test(
    "a completed standalone task keeps its estimate and stays completed",
    .scenario("day-calendar", "A completed task with no repeat rule"),
    .scenario("day-calendar", "The estimate stays"),
    .scenario("day-calendar", "Dragged to a new time"))
  func aCompletedStandaloneTask() throws {
    let events = try makeCommands().updateBlock(
      BlockID("b1"), title: "", start: 600, end: 720, log: completedStandalone)

    let state = LibraryState.replay(completedStandalone + events)
    let block = try #require(state.block(BlockID("b1"))?.block)
    #expect((block.start, block.end) == (600, 720))
    #expect(block.isDone)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
    #expect(state.context(.default).completedTasks.first?.item.estimate == 60)
  }

  @Test(
    "the ticked entry of a series takes the new start and length and stays ticked",
    .scenario("day-calendar", "A ticked block of a repeating task"),
    .scenario("day-calendar", "Dragged ticked block of a repeating task"))
  func theEntryOfASeriesFollows() throws {
    let events = try makeCommands().updateBlock(BlockID("b1"), title: "", start: 600, end: 690, log: seriesTicked)

    let state = LibraryState.replay(seriesTicked + events)
    #expect(
      state.entries(of: TaskID("s1")).first
        == TaskEntry(id: EntryID("n1"), text: "morning", isDone: true, date: monday, start: 600, minutes: 90))
    #expect(state.entries(of: TaskID("s1")).count == 2)
  }

  @Test(
    "the ticked step of a task in steps follows and the task stays open",
    .scenario("day-calendar", "A ticked block of a task with no rule"))
  func theStepFollows() throws {
    let events = try makeCommands().updateBlock(BlockID("b1"), title: "", start: 570, end: 600, log: stepsTicked)

    let state = LibraryState.replay(stepsTicked + events)
    #expect(
      state.entries(of: TaskID("t1")).first
        == TaskEntry(id: EntryID("n1"), text: "book flights", isDone: true, date: monday, start: 570, minutes: 30))
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test(
    "the entry of a block not ticked follows it, with no tick and no length",
    .scenario("entries-and-steps", "A block moved"))
  func anOpenBlocksEntryFollows() throws {
    let events = try makeCommands().updateBlock(BlockID("b2"), title: "", start: 1100, end: 1160, log: seriesTicked)

    let state = LibraryState.replay(seriesTicked + events)
    #expect(
      state.entries(of: TaskID("s1")).last
        == TaskEntry(id: EntryID("n2"), text: "evening", isDone: false, date: monday, start: 1100))
  }

  @Test("a change that moves nothing writes nothing")
  func nothingChangedWritesNothing() throws {
    let events = try makeCommands().updateBlock(BlockID("b1"), title: "", start: 540, end: 600, log: seriesTicked)

    #expect(events.isEmpty)
  }
}
