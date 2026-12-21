import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")

/// A standalone task done on Monday with its one block, ticked, from 09:00 to 10:00.
private let doneWithBlock = [
  captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
  scheduled("t1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 4), blockTicked("b1", lamport: 5),
  completed("t1", on: "2026-10-19", lamport: 6),
]

/// A standalone task done on Monday that never had a block.
private let doneWithNoBlock = [
  captured("t1", "write report", lamport: 1), completed("t1", on: "2026-10-19", lamport: 2),
]

@Suite("When a block is added to a completed standalone task")
struct AddBlockToCompletedTests {
  @Test(
    "it becomes an open multiple task whose History starts with the done block's entry and has a new open block",
    .scenario("day-calendar", "A done task goes on"))
  func aDoneTaskGoesOn() throws {
    let events = try makeCommands().addBlockToCompleted(
      taskID: TaskID("t1"), doneBlock: BlockID("b1"), on: tuesday, hours: DayHours(start: 600, end: 660),
      log: doneWithBlock)

    let state = LibraryState.replay(doneWithBlock + events)
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
    #expect(state.mode(of: TaskID("t1")) == .multiple)
    let entries = state.entries(of: TaskID("t1"))
    #expect(entries.map(\.isDone) == [true, false])
    #expect(entries[0].date == monday)
    #expect(entries[0].start == 540)
    #expect(entries[0].minutes == 60)
    let blocks = state.blocks(of: TaskID("t1"))
    #expect(blocks.map(\.block.isDone) == [true, false])
    #expect(blocks[0].block.entryID == entries[0].id)
    #expect(blocks[1].block.entryID == entries[1].id)
    #expect(state.blocks(of: TaskID("t1"), on: tuesday).map(\.start) == [600])
  }

  @Test(
    "with no block, its History starts with an entry for the day it was done, and the new entry has a block",
    .scenario("day-calendar", "A done task with no block goes on"))
  func aDoneTaskWithNoBlockGoesOn() throws {
    let events = try makeCommands().addBlockToCompleted(
      taskID: TaskID("t1"), doneBlock: nil, on: tuesday, hours: DayHours(start: 600, end: 660), log: doneWithNoBlock)

    let state = LibraryState.replay(doneWithNoBlock + events)
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
    let entries = state.entries(of: TaskID("t1"))
    #expect(entries.map(\.isDone) == [true, false])
    #expect(entries[0].date == monday)
    #expect(entries[0].start == nil)
    #expect(state.blocks(of: TaskID("t1")).map(\.block.isDone) == [false])
  }

  @Test("a task that is not completed and standalone is refused, and nothing is written")
  func otherTasksAreRefused() {
    let open = [captured("t1", "write report", lamport: 1)]
    let multiple = open + [modeSet("t1", .multiple, lamport: 2), completed("t1", on: "2026-10-19", lamport: 3)]

    #expect(throws: CommandError.noCompletedTask(TaskID("t1"))) {
      try makeCommands().addBlockToCompleted(
        taskID: TaskID("t1"), doneBlock: nil, on: tuesday, hours: DayHours(start: 600, end: 660), log: open)
    }
    #expect(throws: CommandError.noCompletedTask(TaskID("t1"))) {
      try makeCommands().addBlockToCompleted(
        taskID: TaskID("t1"), doneBlock: nil, on: tuesday, hours: DayHours(start: 600, end: 660), log: multiple)
    }
  }

  @Test("hours that do not fit a day are refused, and the task stays completed")
  func badHoursAreRefused() {
    #expect(throws: CommandError.invalidHours) {
      try makeCommands().addBlockToCompleted(
        taskID: TaskID("t1"), doneBlock: nil, on: tuesday, hours: DayHours(start: 700, end: 600), log: doneWithNoBlock)
    }
  }

  @Test(
    "undoing it makes the task completed and standalone again, with no entry and its block ticked as it was",
    .scenario("day-calendar", "One Undo takes it back"))
  func oneUndoTakesItBack() throws {
    let state = LibraryState.replay(doneWithBlock)
    let commands = makeCommands()
    let events = try commands.addBlockToCompleted(
      taskID: TaskID("t1"), doneBlock: BlockID("b1"), on: tuesday, hours: DayHours(start: 600, end: 660),
      log: doneWithBlock)

    let step = try #require(state.undoStep(for: events.map(\.payload)))

    let undone = LibraryState.replay(
      doneWithBlock + events + commands.append(step.backward, log: doneWithBlock + events))
    #expect(undone.context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
    #expect(undone.mode(of: TaskID("t1")) == .standalone)
    #expect(undone.entries(of: TaskID("t1")).isEmpty)
    #expect(undone.blocks(of: TaskID("t1")).map(\.block.isDone) == [true])
    #expect(undone.blocks(of: TaskID("t1")).map(\.block.entryID) == [nil])
  }
}
