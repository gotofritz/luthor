import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func plan(_ events: [EventEnvelope], on day: CalendarDate = monday) -> DayPlan {
  LibraryState.replay(events).plan(for: .default, on: day, today: monday)
}

/// A task of 120 minutes planned for Monday.
private let planned: [EventEnvelope] = [
  captured("a", "Write", lamport: 1), estimated("a", as: 120, lamport: 2), scheduled("a", on: "2026-10-19", lamport: 3),
]

/// The same task before it is planned: its blocks are what put it on a day.
private let unplanned: [EventEnvelope] = [captured("a", "Write", lamport: 1), estimated("a", as: 120, lamport: 2)]

@Suite("When a task has blocks on its day")
struct TaskBlockReducerTests {
  @Test(
    "a task can have several blocks on a day, each laid out with its own start and length",
    .scenario("blocks", "Several blocks on a day"))
  func severalBlocksEachWithItsOwnTimes() {
    let events =
      unplanned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4),
        taskBlockSet("b2", task: "a", 780, 870, on: "2026-10-19", lamport: 5),
      ]

    let slots = plan(events).slots()

    #expect(slots.map(\.start) == [540, 780])
    #expect(slots.map(\.end) == [600, 870])
    #expect(slots.map(\.blockID) == [BlockID("b1"), BlockID("b2")])
    #expect(slots.map(\.entry.task.id) == [TaskID("a"), TaskID("a")])
    #expect(plan(events).entries.map(\.task.id) == [TaskID("a")])
    #expect(plan(events).entries.first?.blocks.map(\.id) == [BlockID("b1"), BlockID("b2")])
  }

  @Test("a task with blocks has no implicit slot from its estimate")
  func noImplicitSlotWhenBlocked() {
    let events = unplanned + [taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-19", lamport: 4)]

    #expect(plan(events).slots().map(\.start) == [780])
    #expect(plan(events).slots().map(\.end) == [840])
  }

  @Test("a block is not an untracked block of the day")
  func aTaskBlockIsNotUntracked() {
    let events = planned + [taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-19", lamport: 4)]

    #expect(plan(events).blocks.isEmpty)
  }

  @Test(
    "a task without blocks keeps following the plan with the length of its estimate",
    .scenario("blocks", "A task with no blocks flows"))
  func aTaskWithoutBlocksFlows() {
    #expect(plan(planned).slots().map(\.end) == [Settings.defaultDayStart + 120])
    #expect(plan(planned).slots().first?.blockID == nil)
  }

  @Test("a block puts its task on the block's day, whichever day the task is planned for, and nowhere else")
  func aBlockPutsTheTaskOnItsDay() {
    let events = planned + [taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-20", lamport: 4)]
    let tuesday = date("2026-10-20")

    #expect(plan(events, on: tuesday).entries.map(\.task.id) == [TaskID("a")])
    #expect(plan(events, on: tuesday).slots().map(\.start) == [780])
    #expect(plan(events, on: tuesday).candidates.isEmpty)
    #expect(plan(events).entries.map(\.task.id) == [TaskID("a")])
    #expect(plan(events).slots().first?.blockID == nil)
  }

  @Test("a task can have blocks on several days")
  func blocksOnSeveralDays() {
    let events =
      unplanned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4),
        taskBlockSet("b2", task: "a", 780, 840, on: "2026-10-20", lamport: 5),
      ]

    #expect(plan(events).slots().map(\.blockID) == [BlockID("b1")])
    #expect(plan(events, on: date("2026-10-20")).slots().map(\.blockID) == [BlockID("b2")])
  }

  @Test("a block for a task that does not exist, or hours that do not fit a day, is ignored")
  func missingTaskAndBadHoursAreIgnored() {
    let events =
      planned + [
        taskBlockSet("b1", task: "zzz", 780, 840, on: "2026-10-19", lamport: 4),
        taskBlockSet("b2", task: "a", 840, 780, on: "2026-10-19", lamport: 5),
      ]

    let state = LibraryState.replay(events)
    #expect(plan(events).slots().first?.blockID == nil)
    #expect(state.ignoredEvents[.itemMissing] == 1)
    #expect(state.ignoredEvents[.invalidPlacement] == 1)
  }

  @Test(
    "setting a block again changes its times, and removing it takes it off the day",
    .scenario("blocks", "Setting again and removing"))
  func settingAgainAndRemoving() {
    let moved =
      unplanned + [
        taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-19", lamport: 4),
        taskBlockSet("b1", task: "a", 600, 690, on: "2026-10-19", lamport: 5),
      ]

    #expect(plan(moved).slots().map(\.start) == [600])
    #expect(plan(moved).slots().map(\.end) == [690])
    #expect(plan(moved + [blockDeleted("b1", lamport: 6)]).slots().isEmpty)
  }

  @Test("taking the task off its planned day or planning it for another leaves its blocks where they are")
  func planningDoesNotMoveBlocks() {
    let blocked = planned + [taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-19", entry: "plan-a", lamport: 4)]
    let other = blocked + [scheduled("a", on: "2026-10-20", lamport: 5)]

    #expect(plan(other).slots().map(\.blockID) == [BlockID("b1")])
    #expect(plan(other, on: date("2026-10-20")).entries.map(\.task.id) == [TaskID("a")])
    #expect(plan(blocked + [unscheduled("a", lamport: 5)]).slots().map(\.blockID) == [BlockID("b1")])
  }

  @Test(
    "a ticked block keeps its place while the others go round it", .scenario("blocks", "A ticked block keeps its place")
  )
  func aTickedBlockKeepsItsPlace() {
    let events =
      unplanned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4),
        taskBlockSet("b2", task: "a", 570, 630, on: "2026-10-19", lamport: 5),
        blockTicked("b1", lamport: 6),
      ]

    let layout = plan(events).layout()

    #expect(layout.done.map(\.blockID) == [BlockID("b1")])
    #expect(layout.done.map(\.start) == [540])
    #expect(layout.slots.map(\.blockID) == [BlockID("b2")])
    #expect(layout.slots.map(\.start) == [600])
  }

  @Test(
    "unticking a block lets it move again; ticking one that does not exist is ignored", .scenario("blocks", "Unticked"))
  func unticking() {
    let events =
      unplanned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4),
        blockTicked("b1", lamport: 5), blockTicked("b1", done: false, lamport: 6),
        blockTicked("nope", lamport: 7),
      ]

    #expect(plan(events).layout().done.isEmpty)
    #expect(plan(events).layout().slots.map(\.blockID) == [BlockID("b1")])
    #expect(LibraryState.replay(events).ignoredEvents[.itemMissing] == 1)
  }

  @Test("setting a ticked block again leaves it ticked")
  func settingATickedBlockAgainKeepsTheTick() {
    let events =
      planned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4), blockTicked("b1", lamport: 5),
        taskBlockSet("b1", task: "a", 560, 620, on: "2026-10-19", lamport: 6),
      ]

    #expect(plan(events).layout().done.map(\.start) == [560])
  }

  @Test(
    "the blocks of a task that is done stay where they were, ticked or not", .scenario("blocks", "A task that is done"))
  func theBlocksOfADoneTaskStay() {
    let events =
      planned + [
        taskBlockSet("b1", task: "a", 540, 600, on: "2026-10-19", lamport: 4),
        taskBlockSet("b2", task: "a", 780, 840, on: "2026-10-19", lamport: 5),
        completed("a", lamport: 6),
      ]

    let layout = plan(events).layout()

    #expect(layout.done.map(\.start) == [540, 780])
    #expect(layout.done.map(\.end) == [600, 840])
    #expect(layout.slots.isEmpty)
  }

  @Test(
    "deleting the task or taking it to another context takes its blocks with it",
    .scenario("blocks", "The task is deleted"))
  func deletingOrMovingTheTaskTakesItsBlocks() {
    let blocked = planned + [taskBlockSet("b1", task: "a", 780, 840, on: "2026-10-19", lamport: 4)]
    let deleted = blocked + [taskDeleted("a", lamport: 5)]

    #expect(LibraryState.replay(deleted).blocks(in: .default, on: monday).isEmpty)
  }
}

@Suite("When a block points at no task")
struct UntrackedBlockReducerTests {
  @Test("it is an untracked block of the day, and an old block of untracked time is the same thing")
  func anOldBlockOfUntrackedTimeIsTheSameThing() {
    let events = [
      untrackedBlockSet("b1", "Lunch", 750, 810, on: "2026-10-19", lamport: 1),
      blockSet("b2", "Gym", 600, 660, on: "2026-10-19", lamport: 2),
    ]

    #expect(
      plan(events).blocks == [
        DayBlock(id: BlockID("b2"), title: "Gym", start: 600, end: 660),
        DayBlock(id: BlockID("b1"), title: "Lunch", start: 750, end: 810),
      ])
  }

  @Test("either kind of removal takes either kind of block off the day")
  func removalTakesEitherKindOff() {
    let events = [
      untrackedBlockSet("b1", "Lunch", 750, 810, on: "2026-10-19", lamport: 1),
      blockSet("b2", "Gym", 600, 660, on: "2026-10-19", lamport: 2),
      blockDeleted("b2", lamport: 3), blockRemoved("b1", lamport: 4),
    ]

    #expect(plan(events).blocks.isEmpty)
  }

  @Test("a ticked untracked block keeps its place and tasks go round it")
  func aTickedUntrackedBlockKeepsItsPlace() {
    let events =
      planned + [
        untrackedBlockSet("b1", "Lunch", 540, 600, on: "2026-10-19", lamport: 4), blockTicked("b1", lamport: 5),
      ]

    let layout = plan(events).layout()
    #expect(layout.blocks.map(\.isDone) == [true])
    #expect(layout.slots.map(\.start) == [600])
  }

  @Test("it is dropped with its context")
  func droppedWithItsContext() {
    let events = [
      contextCreated("work", "Work", lamport: 1),
      untrackedBlockSet("b1", "Lunch", 750, 810, on: "2026-10-19", context: "work", lamport: 2),
      contextDeleted("work", lamport: 3),
    ]

    #expect(LibraryState.replay(events).blocks(in: ContextID("work"), on: monday).isEmpty)
  }

  @Test("a block for a context that does not exist is ignored")
  func aBlockForAMissingContextIsIgnored() {
    let events = [untrackedBlockSet("b1", "Lunch", 750, 810, on: "2026-10-19", context: "nope", lamport: 1)]

    #expect(LibraryState.replay(events).ignoredEvents[.contextMissing] == 1)
  }
}

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When blocks are made by command")
struct BlockCommandTests {
  private let log = planned

  @Test("a block of a task on another day takes the entry that carries the plan to that day")
  func aBlockOfATask() throws {
    let events = try makeCommands().addBlock(
      forTask: TaskID("a"), on: date("2026-10-20"), start: 600, end: 660, log: log)

    let state = LibraryState.replay(log + events)
    #expect(events.count == 2)
    #expect(state.scheduledDate(of: TaskID("a")) == date("2026-10-20"))
    #expect(state.plannedDays(of: TaskID("a")) == [date("2026-10-20")])
    #expect(state.blocks(of: TaskID("a")).map(\.date) == [date("2026-10-20")])
  }

  @Test("a block of a task planned for no day plans it for that day", .scenario("blocks", "A block plans the task"))
  func aBlockPlansAnUnplannedTask() throws {
    let unplanned = [captured("a", "Write", lamport: 1)]

    let events = try makeCommands().addBlock(forTask: TaskID("a"), on: monday, start: 600, end: 660, log: unplanned)

    #expect(LibraryState.replay(unplanned + events).scheduledDate(of: TaskID("a")) == monday)
  }

  @Test(
    "hours that do not fit a day, a task that is not open and a block that is not there are refused",
    .scenario("blocks", "Bad hours"))
  func refusals() {
    let commands = makeCommands()

    #expect(throws: CommandError.invalidHours) {
      try commands.addBlock(forTask: TaskID("a"), on: monday, start: 660, end: 600, log: log)
    }
    #expect(throws: CommandError.noOpenTask("zzz")) {
      try commands.addBlock(forTask: TaskID("zzz"), on: monday, start: 600, end: 660, log: log)
    }
    #expect(throws: CommandError.noBlock(BlockID("nope"))) { try commands.removeBlock(BlockID("nope"), log: log) }
    #expect(throws: CommandError.noBlock(BlockID("nope"))) {
      try commands.tickBlock(BlockID("nope"), isDone: true, log: log)
    }
  }

  @Test("changing nothing, or ticking a block as it is, writes nothing")
  func changingNothingWritesNothing() throws {
    let blocked = log + [taskBlockSet("b1", task: "a", 600, 660, on: "2026-10-19")]

    #expect(try makeCommands().updateBlock(BlockID("b1"), title: "x", start: 600, end: 660, log: blocked).isEmpty)
    #expect(try makeCommands().tickBlock(BlockID("b1"), isDone: false, log: blocked).isEmpty)
  }

  @Test(
    "planning the task for another day takes its blocks off the day it leaves, and blocks on other days stay",
    .scenario("blocks", "Planned for another day"))
  func planningForAnotherDayTakesTheBlocksOffTheOldDay() throws {
    let blocked =
      log + [
        taskBlockSet("b1", task: "a", 600, 660, on: "2026-10-19"),
        taskBlockSet("b2", task: "a", 600, 660, on: "2026-10-22"),
      ]

    let events = try makeCommands().schedule(taskID: TaskID("a"), on: date("2026-10-20"), log: blocked)

    let state = LibraryState.replay(blocked + events)
    #expect(state.blocks(of: TaskID("a")).map(\.block.id) == [BlockID("b2")])
  }

  @Test("taking a task off a day removes its blocks there; a task on the day by a block alone stays planned elsewhere")
  func takingATaskOffADay() throws {
    let blocked =
      log + [
        taskBlockSet("b1", task: "a", 600, 660, on: "2026-10-19"),
        taskBlockSet("b2", task: "a", 600, 660, on: "2026-10-22"),
      ]

    let events = try makeCommands().removeFromDay(taskID: TaskID("a"), on: date("2026-10-22"), log: blocked)

    let state = LibraryState.replay(blocked + events)
    #expect(state.blocks(of: TaskID("a")).map(\.block.id) == [BlockID("b1")])
    #expect(state.scheduledDate(of: TaskID("a")) == monday)
  }
}
