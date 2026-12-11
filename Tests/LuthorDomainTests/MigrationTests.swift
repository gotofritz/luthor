import LuthorDomain
import LuthorTestSupport
import Testing

private func migrate(_ log: [EventEnvelope]) throws -> (events: [EventEnvelope], state: LibraryState) {
  let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
  let events = try commands.migrateOldData(log: log)
  return (events, LibraryState.replay(log + events))
}

extension LibraryState {
  /// Whether a task or project with this ID is in the default context, open or finished.
  fileprivate func exists(_ id: String) -> Bool {
    let state = context(.default)
    let id = TaskID(id)
    return state.openTasks.contains { $0.id == id } || state.completedTasks.contains { $0.item.id == id }
      || state.projects.contains { $0.id == id } || state.completedProjects.contains { $0.item.id == id }
  }
}

private let weekly = RepeatRule(every: 1, unit: .week)

@Suite("When a repeating task left finished copies behind")
struct RepeatingChainMigrationTests {
  /// t1 done on 10-05 (25 minutes typed), its copy t2 done on 10-12, and the open copy t3.
  private let chain = [
    captured("t1", "water the plants", lamport: 1), repeatSet("t1", weekly, lamport: 2),
    timeLogged("t1", on: "2026-10-05", minutes: 25, lamport: 3), completed("t1", on: "2026-10-05", lamport: 4),
    recurred("t1", as: "t2", due: "2026-10-12", lamport: 5), completed("t2", on: "2026-10-12", lamport: 6),
    recurred("t2", as: "t3", due: "2026-10-19", lamport: 7),
  ]

  @Test("the open copy becomes one series with an entry for each finished one, oldest first")
  func oneSeriesWithTheHistory() throws {
    let state = try migrate(chain).state
    let task = TaskID("t3")

    #expect(state.mode(of: task) == .series)
    #expect(state.entries(of: task).map(\.text) == ["Done", "Done"])
    #expect(state.entries(of: task).map(\.isDone) == [true, true])
    #expect(state.entries(of: task).compactMap(\.date) == [date("2026-10-05"), date("2026-10-12")])
    #expect(state.repeatRule(of: task) == weekly)
  }

  @Test("the finished copies are gone and the minutes typed for one are kept on its entry")
  func copiesAreGoneMinutesKept() throws {
    let state = try migrate(chain).state

    #expect(!state.exists("t1"))
    #expect(!state.exists("t2"))
    #expect(state.entries(of: TaskID("t3")).first?.minutes == 25)
    #expect(state.loggedMinutes(of: TaskID("t3"), on: date("2026-10-05")) == 25)
  }

  @Test("the notes of a finished copy are kept in its entry's text")
  func notesAreKept() throws {
    let log = chain + [noted("t1", "left the cactus", lamport: 8)]

    let state = try migrate(log).state

    #expect(state.entries(of: TaskID("t3")).first?.text == "Done — left the cactus")
  }

  @Test("the blocks of a finished copy move to the series, pointing at its entry and still ticked")
  func blocksMove() throws {
    let log = [
      captured("t1", "water the plants", lamport: 1), repeatSet("t1", weekly, lamport: 2),
      taskBlockSet("b1", task: "t1", 540, 570, on: "2026-10-05", lamport: 3), blockTicked("b1", lamport: 4),
      completed("t1", on: "2026-10-05", lamport: 5), recurred("t1", as: "t3", due: "2026-10-12", lamport: 6),
    ]

    let state = try migrate(log).state
    let blocks = state.blocks(of: TaskID("t3"))
    let entry = state.entries(of: TaskID("t3")).first

    #expect(blocks.count == 1)
    #expect(blocks.first?.date == date("2026-10-05"))
    #expect(blocks.first?.block.isDone == true)
    #expect(blocks.first?.block.entryID == entry?.id)
    #expect(entry?.start == 540)
    #expect(entry?.minutes == 30)
  }

  @Test("an ad hoc chain becomes a series that is no longer ad hoc")
  func adHocChain() throws {
    let log = [
      captured("a1", "email Sam", lamport: 1), adHocSet("a1", lamport: 2),
      completed("a1", on: "2026-10-05", lamport: 3),
      recycled("a1", as: "a2", lamport: 4), completed("a2", on: "2026-10-06", lamport: 5),
      recycled("a2", as: "a3", lamport: 6),
    ]

    let state = try migrate(log).state

    #expect(state.mode(of: TaskID("a3")) == .series)
    #expect(!state.isAdHoc(TaskID("a3")))
    #expect(state.entries(of: TaskID("a3")).count == 2)
    #expect(!state.exists("a1") && !state.exists("a2"))
  }

  @Test("an ad hoc task with no finished copy becomes a series and loses its flag")
  func loneAdHocTask() throws {
    let log = [captured("a1", "email Sam", lamport: 1), adHocSet("a1", lamport: 2)]

    let state = try migrate(log).state

    #expect(state.mode(of: TaskID("a1")) == .series)
    #expect(!state.isAdHoc(TaskID("a1")))
    #expect(try migrate(log + migrate(log).events).events.isEmpty)
  }

  @Test("a second run finds nothing to do")
  func secondRunDoesNothing() throws {
    let first = try migrate(chain)

    let second = try migrate(chain + first.events)

    #expect(second.events.isEmpty)
  }

  @Test("a project that repeats is left alone, as it is still copied")
  func projectsAreLeftAlone() throws {
    let log = [
      projectCreated("p1", "Newsletter", lamport: 1), repeatSet("p1", weekly, lamport: 2),
      projectCompleted("p1", lamport: 3), recurred("p1", as: "p2", due: "2026-10-12", lamport: 4),
    ]

    let result = try migrate(log)

    #expect(result.events.isEmpty)
    #expect(result.state.exists("p1"))
  }

  @Test("a copy that was dropped, not finished, stays where it is")
  func droppedCopiesStay() throws {
    let log = [
      captured("t1", "water", lamport: 1), dropped("t1", lamport: 2),
      recurred("t1", as: "t2", due: "2026-10-12", lamport: 3),
    ]

    let result = try migrate(log)

    #expect(result.events.isEmpty)
    #expect(result.state.mode(of: TaskID("t2")) != .series)
  }
}

@Suite("When a task was split into copies")
struct SplitFamilyMigrationTests {
  /// s1 is the first task and still open; s2 was split off it and done on 10-06 (30 minutes typed); s3 off s2, open.
  private let family = [
    captured("s1", "write report", lamport: 1), captured("s2", "write report", lamport: 2),
    splitOff("s2", from: "s1", lamport: 3), captured("s3", "write report, part 3", lamport: 4),
    splitOff("s3", from: "s2", lamport: 5), timeLogged("s2", on: "2026-10-06", minutes: 30, lamport: 6),
    completed("s2", on: "2026-10-06", lamport: 7),
  ]

  @Test("the first open task becomes a steps task with a step for each task of the family, in order")
  func stepsOfTheFirstOpenTask() throws {
    let state = try migrate(family).state
    let task = TaskID("s1")
    let entries = state.entries(of: task)

    #expect(state.mode(of: task) == .steps)
    #expect(entries.map(\.text) == ["write report", "write report", "write report, part 3"])
    #expect(entries.map(\.isDone) == [false, true, false])
    #expect(entries[1].date == date("2026-10-06"))
    #expect(entries[1].minutes == 30)
  }

  @Test("the other tasks are gone")
  func othersAreGone() throws {
    let state = try migrate(family).state

    #expect(state.exists("s1"))
    #expect(!state.exists("s2") && !state.exists("s3"))
  }

  @Test("a block of a step moves to the steps task, pointing at its step")
  func blockOfAStepMoves() throws {
    let log = family + [taskBlockSet("b3", task: "s3", 600, 660, on: "2026-10-08", lamport: 8)]

    let state = try migrate(log).state
    let blocks = state.blocks(of: TaskID("s1"))
    let step = state.entries(of: TaskID("s1"))[2]

    #expect(blocks.count == 1)
    #expect(blocks.first?.block.start == 600 && blocks.first?.block.end == 660)
    #expect(blocks.first?.block.entryID == step.id)
    #expect(blocks.first?.block.isDone == false)
  }

  @Test("a block of the first task points at its own step, and stays ticked")
  func ownBlockPointsAtItsStep() throws {
    let log = [
      captured("s1", "write", lamport: 1), taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-08", lamport: 2),
      blockTicked("b1", lamport: 3), captured("s2", "write", lamport: 4), splitOff("s2", from: "s1", lamport: 5),
    ]

    let state = try migrate(log).state
    let blocks = state.blocks(of: TaskID("s1"))

    #expect(blocks.count == 1)
    #expect(blocks.first?.block.id == BlockID("b1"))
    #expect(blocks.first?.block.entryID == state.entries(of: TaskID("s1")).first?.id)
    #expect(blocks.first?.block.isDone == true)
  }

  @Test("a second run finds nothing to do")
  func secondRunDoesNothing() throws {
    let first = try migrate(family)

    #expect(try migrate(family + first.events).events.isEmpty)
  }

  @Test("a family with no open task is left as it is")
  func finishedFamilyStays() throws {
    let log = [
      captured("s1", "write", lamport: 1), captured("s2", "write", lamport: 2), splitOff("s2", from: "s1", lamport: 3),
      completed("s1", on: "2026-10-05", lamport: 4), completed("s2", on: "2026-10-06", lamport: 5),
    ]

    #expect(try migrate(log).events.isEmpty)
  }
}

@Suite("When blocks of untracked time were written the old way")
struct UntrackedBlockMigrationTests {
  private let log = [
    dayBlockSet("lunch", "Lunch", 720, 780, on: "2026-10-19", lamport: 1),
    dayBlockSet("gone", "Dentist", 900, 960, on: "2026-10-19", lamport: 2), dayBlockRemoved("gone", lamport: 3),
  ]

  @Test("each one still on its day is written again as a block with no task")
  func writtenAsBlocks() throws {
    let result = try migrate(log)

    #expect(result.events.count == 1)
    if case .blockSet(let block) = result.events.first?.payload {
      #expect(block.blockID == BlockID("lunch") && block.taskID == nil && block.title == "Lunch")
      #expect(block.start == 720 && block.end == 780 && block.date == date("2026-10-19"))
    } else {
      Issue.record("expected a BlockSet")
    }
  }

  @Test("the calendar is unchanged and a second run finds nothing to do")
  func unchangedAndOnce() throws {
    let result = try migrate(log)
    let before = LibraryState.replay(log).blocks(in: ContextID("default"), on: date("2026-10-19"))

    #expect(result.state.blocks(in: ContextID("default"), on: date("2026-10-19")) == before)
    #expect(try migrate(log + result.events).events.isEmpty)
  }
}
