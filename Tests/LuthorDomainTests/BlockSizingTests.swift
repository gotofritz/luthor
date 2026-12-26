import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")
private let wednesday = date("2026-10-21")

private func lengths(_ state: LibraryState, _ task: String) -> [Int] {
  state.blocks(of: TaskID(task)).map { $0.block.end - $0.block.start }
}

@Suite("When the estimate of a standalone task changes")
struct StandaloneEstimateTests {
  private let log = [
    captured("p1", "write", lamport: 1), estimated("p1", as: 60, lamport: 2),
    scheduled("p1", on: "2026-10-19", lamport: 3),
    taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  ]

  @Test("its one block takes the new length and keeps its start", .scenario("blocks", "The block follows"))
  func theBlockFollows() throws {
    let events = try makeCommands().estimate(taskID: TaskID("p1"), as: 90, today: monday, log: log)

    let block = LibraryState.replay(log + events).block(BlockID("b1"))?.block
    #expect(block?.start == 540)
    #expect(block?.end == 630)
  }

  @Test("a block that was stretched by hand keeps its length", .scenario("blocks", "Sized by hand"))
  func handSizedKeepsItsLength() throws {
    let stretched = log + [taskBlockSet("b1", task: "p1", 540, 720, on: "2026-10-19", sizedByHand: true, lamport: 5)]

    let events = try makeCommands().estimate(taskID: TaskID("p1"), as: 90, today: monday, log: stretched)

    #expect(lengths(LibraryState.replay(stretched + events), "p1") == [180])
  }

  @Test("a ticked block keeps its length", .scenario("blocks", "Ticked blocks keep their length"))
  func tickedBlockKeepsItsLength() throws {
    let ticked = log + [blockTicked("b1", lamport: 5)]

    let events = try makeCommands().estimate(taskID: TaskID("p1"), as: 90, today: monday, log: ticked)

    #expect(events.count == 1)
    #expect(lengths(LibraryState.replay(ticked + events), "p1") == [60])
  }

  @Test("a block cannot run past the end of the day")
  func stopsAtTheEndOfTheDay() throws {
    let late = log + [taskBlockSet("b1", task: "p1", 1740, 1770, on: "2026-10-19", lamport: 5)]

    let events = try makeCommands().estimate(taskID: TaskID("p1"), as: 120, today: monday, log: late)

    #expect(LibraryState.replay(late + events).block(BlockID("b1"))?.block.end == DayHours.latest)
  }

  @Test("clearing the estimate sizes the block to the context's default")
  func clearedEstimateUsesTheDefault() throws {
    let events = try makeCommands().estimate(taskID: TaskID("p1"), as: nil, today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(lengths(state, "p1") == [state.settings(for: .default).defaultEstimateMinutes])
  }
}

@Suite("When the estimate of a series or a task in steps changes")
struct SeriesEstimateTests {
  private let log = [
    captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
    estimated("s1", as: 30, lamport: 3),
    taskBlockSet("early", task: "s1", 540, 570, on: "2026-10-19", entry: "n0", lamport: 4),
    taskBlockSet("b1", task: "s1", 600, 630, on: "2026-10-20", entry: "n1", lamport: 5),
    taskBlockSet("b2", task: "s1", 600, 660, on: "2026-10-21", entry: "n2", sizedByHand: true, lamport: 6),
    taskBlockSet("b3", task: "s1", 600, 630, on: "2026-10-22", entry: "n3", lamport: 7),
    blockTicked("b3", lamport: 8),
  ]

  @Test("the open blocks from today on are resized, except the hand-sized one and the ticked one")
  func resizesTheOthers() throws {
    let events = try makeCommands().estimate(taskID: TaskID("s1"), as: 45, today: tuesday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.block(BlockID("b1"))?.block.end == 645)
    #expect(state.block(BlockID("b2"))?.block.end == 660)
    #expect(state.block(BlockID("b3"))?.block.end == 630)
    #expect(state.block(BlockID("early"))?.block.end == 570)
  }

  @Test("a block resized to the estimate by hand follows it again")
  func handSizeBackToTheEstimate() throws {
    let commands = makeCommands()
    let resized = try commands.updateBlock(BlockID("b2"), title: "", start: 600, end: 630, log: log)

    let events = try commands.estimate(taskID: TaskID("s1"), as: 45, today: tuesday, log: log + resized)

    #expect(LibraryState.replay(log + resized + events).block(BlockID("b2"))?.block.end == 645)
  }
}

@Suite("When a block is resized by hand")
struct HandSizedBlockTests {
  private let log = [
    captured("p1", "write", lamport: 1), estimated("p1", as: 60, lamport: 2),
    taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 3),
  ]

  @Test("a new length marks the block, and the mark is kept when it is moved", .scenario("blocks", "Sized by hand"))
  func newLengthMarksIt() throws {
    let commands = makeCommands()
    let stretched = try commands.updateBlock(BlockID("b1"), title: "", start: 540, end: 660, log: log)
    let moved = try commands.updateBlock(BlockID("b1"), title: "", start: 600, end: 720, log: log + stretched)

    #expect(LibraryState.replay(log + stretched).block(BlockID("b1"))?.block.isSizedByHand == true)
    #expect(LibraryState.replay(log + stretched + moved).block(BlockID("b1"))?.block.isSizedByHand == true)
  }

  @Test("moving it without changing its length does not mark it")
  func movingDoesNotMarkIt() throws {
    let moved = try makeCommands().updateBlock(BlockID("b1"), title: "", start: 600, end: 660, log: log)

    #expect(LibraryState.replay(log + moved).block(BlockID("b1"))?.block.isSizedByHand == false)
  }

  @Test("the mark survives a compaction, which writes the block again")
  func markSurvivesCompaction() {
    let marked = log + [taskBlockSet("b1", task: "p1", 540, 660, on: "2026-10-19", sizedByHand: true, lamport: 4)]

    let again = LibraryState.replay(marked).standingBlockEvents

    guard case .blockSet(let set) = again.first else {
      Issue.record("no block written")
      return
    }
    #expect(set.sizedByHand == true)
  }

  @Test("undoing an edit of the length puts the mark back as it was")
  func undoRestoresTheMark() throws {
    let stretched = try makeCommands().updateBlock(BlockID("b1"), title: "", start: 540, end: 660, log: log)
    let payloads = stretched.map(\.payload)

    let step = LibraryState.replay(log).undoStep(for: payloads)

    guard case .blockSet(let restored)? = step?.backward.first else {
      Issue.record("nothing to undo")
      return
    }
    #expect(restored.sizedByHand == nil)
  }
}

@Suite("When the day a task is planned for changes on its card")
struct MoveTaskToDayTests {
  private let log = [
    captured("p1", "write", lamport: 1), estimated("p1", as: 60, lamport: 2),
    scheduled("p1", on: "2026-10-19", lamport: 3),
    taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  ]

  @Test(
    "the open block moves to the new day with its times, and none is left on the old one",
    .scenario("blocks", "Moved to another day"))
  func blockMoves() throws {
    let events = try makeCommands().moveToDay(taskID: TaskID("p1"), to: tuesday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.scheduledDate(of: TaskID("p1")) == tuesday)
    #expect(state.blocks(of: TaskID("p1"), on: monday).isEmpty)
    #expect(state.blocks(of: TaskID("p1"), on: tuesday).map(\.start) == [540])
    #expect(state.blocks(of: TaskID("p1"), on: tuesday).map(\.end) == [600])
    #expect(state.blocks(of: TaskID("p1")).count == 1)
  }

  @Test("a someday task picked for another day is promoted and moved", .scenario("day-planning", "A someday task"))
  func somedayTaskIsPromotedAndMoved() throws {
    let someday = log + [prioritized("p1", as: .someday, lamport: 5)]

    let events = try makeCommands().moveToDay(taskID: TaskID("p1"), to: tuesday, log: someday)

    let state = LibraryState.replay(someday + events)
    #expect(state.context(.default).openTasks.first { $0.id == TaskID("p1") }?.priority == nil)
    #expect(state.scheduledDate(of: TaskID("p1")) == tuesday)
  }

  @Test("a ticked block stays where it was, as history", .scenario("blocks", "Moved to another day"))
  func tickedBlockStays() throws {
    let ticked = log + [blockTicked("b1", lamport: 5)]

    let events = try makeCommands().moveToDay(taskID: TaskID("p1"), to: tuesday, log: ticked)

    let state = LibraryState.replay(ticked + events)
    #expect(state.blocks(of: TaskID("p1"), on: monday).count == 1)
    #expect(state.blocks(of: TaskID("p1"), on: tuesday).isEmpty)
  }

  @Test("a hand-sized block keeps its hand-sized length and its entry when moved")
  func handSizeAndEntrySurvive() throws {
    let series = [
      captured("s1", "water", lamport: 1), modeSet("s1", .multiple, lamport: 2),
      entrySet("n1", task: "s1", "morning", done: false, lamport: 3), scheduled("s1", on: "2026-10-19", lamport: 4),
      taskBlockSet("b1", task: "s1", 540, 660, on: "2026-10-19", entry: "n1", sizedByHand: true, lamport: 5),
    ]

    let events = try makeCommands().moveToDay(taskID: TaskID("s1"), to: wednesday, log: series)

    let block = LibraryState.replay(series + events).block(BlockID("b1"))
    #expect(block?.date == wednesday)
    #expect(block?.block.entryID == EntryID("n1"))
    #expect(block?.block.isSizedByHand == true)
  }

  @Test("moving it to the day it is on writes nothing")
  func sameDay() throws {
    #expect(try makeCommands().moveToDay(taskID: TaskID("p1"), to: monday, log: log).isEmpty)
  }

  @Test("a task with no block is just planned for the new day")
  func noBlock() throws {
    let bare = [captured("p1", "write", lamport: 1), scheduled("p1", on: "2026-10-19", lamport: 2)]

    let events = try makeCommands().moveToDay(taskID: TaskID("p1"), to: tuesday, log: bare)

    let state = LibraryState.replay(bare + events)
    #expect(state.scheduledDate(of: TaskID("p1")) == tuesday)
    #expect(state.blocks(of: TaskID("p1")).isEmpty)
  }
}
