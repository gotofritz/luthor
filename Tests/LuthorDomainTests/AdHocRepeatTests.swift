import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let nextID = TaskID.recurring(after: TaskID("t1")).rawValue

private func plan(_ events: [EventEnvelope], on day: CalendarDate = monday) -> DayPlan {
  LibraryState.replay(events).plan(for: .default, on: day, today: day)
}

@Suite("When a task is made ad hoc")
struct AdHocSetTests {
  static let blog = [captured("t1", "write a blog post", lamport: 1)]

  @Test("the command writes one TaskAdHocSet, and nothing when the task is that way already")
  func theCommandWritesOneEvent() throws {
    let events = try makeCommands().setAdHoc(taskID: TaskID("t1"), to: true, log: Self.blog)

    #expect(events == [adHocSet("t1", true, id: "id-1", lamport: 2)])
    let again = Self.blog + [adHocSet("t1")]
    #expect(try makeCommands().setAdHoc(taskID: TaskID("t1"), to: true, log: again) == [])
    #expect(try makeCommands().setAdHoc(taskID: TaskID("t1"), to: false, log: Self.blog) == [])
  }

  @Test("a task that repeats on a schedule stops repeating by it")
  func aScheduledRepeatStops() throws {
    let log = Self.blog + [repeatSet("t1", RepeatRule(every: 1, unit: .week), lamport: 2)]

    let events = try makeCommands().setAdHoc(taskID: TaskID("t1"), to: true, log: log)

    #expect(events == [repeatSet("t1", nil, id: "id-1", lamport: 3), adHocSet("t1", id: "id-2", lamport: 4)])
  }

  @Test("giving an ad hoc task a schedule makes it ordinary again")
  func aScheduleMakesItOrdinary() throws {
    let log = Self.blog + [adHocSet("t1")]

    let events = try makeCommands().setRepeat(
      taskID: TaskID("t1"), to: RepeatRule(every: 1, unit: .week), dueIfNone: monday, log: log)

    #expect(events.contains(adHocSet("t1", false, id: "id-2", lamport: 4)))
    #expect(!LibraryState.replay(log + events).isAdHoc(TaskID("t1")))
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().setAdHoc(taskID: TaskID("t9"), to: true, log: Self.blog)
    }
  }

  @Test("it is a flag on the task, taken back by clearing it")
  func itIsAFlag() {
    let flagged = LibraryState.replay(Self.blog + [adHocSet("t1")])
    let cleared = LibraryState.replay(Self.blog + [adHocSet("t1"), adHocSet("t1", false, lamport: 3)])

    #expect(flagged.isAdHoc(TaskID("t1")))
    #expect(!cleared.isAdHoc(TaskID("t1")))
  }

  @Test("undo puts the flag back as it was")
  func undoPutsTheFlagBack() {
    let state = LibraryState.replay(Self.blog)
    let step = state.undoStep(for: [.taskAdHocSet(TaskAdHocSet(taskID: TaskID("t1"), isAdHoc: true))])

    #expect(step?.backward == [.taskAdHocSet(TaskAdHocSet(taskID: TaskID("t1"), isAdHoc: false))])
  }
}

@Suite("When an ad hoc task is completed")
struct AdHocCompletionTests {
  static let log = [captured("t1", "write a blog post", lamport: 1), adHocSet("t1")]

  @Test("the next one follows in the same command, with no day set for it")
  func theNextOneFollows() throws {
    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: Self.log)

    #expect(
      events == [
        completed("t1", id: "id-1", on: "2026-10-19", lamport: 3),
        recycled("t1", as: nextID, id: "id-2", lamport: 4),
      ])
    let state = LibraryState.replay(Self.log + events)
    #expect(state.isAdHoc(TaskID(nextID)))
    #expect(state.dueDate(of: TaskID(nextID)) == nil)
    #expect(state.context(.default).openTasks.map(\.title) == ["write a blog post"])
  }

  @Test("the next one keeps the project, priority and estimate")
  func theNextOneKeepsTheDetails() throws {
    let log = [
      captured("p", "blog", lamport: 1), captured("t1", "write a blog post", under: "p", lamport: 2),
      adHocSet("t1", lamport: 3),
    ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.context(.default).openTasks.first { $0.id == TaskID(nextID) }?.parentID == TaskID("p"))
  }

  @Test("completing it again after a reopen makes no second copy")
  func noSecondCopy() throws {
    let first = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: Self.log)
    let log = Self.log + first + [reopened("t1", lamport: 5)]

    let again = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    #expect(again.count == 1)
  }

  @Test("two devices completing the same task make one next task")
  func twoDevicesMakeOne() {
    let log =
      Self.log + [
        completed("t1", id: "c-a", device: "a", lamport: 3), recycled("t1", as: nextID, id: "r-a", device: "a"),
        completed("t1", id: "c-b", device: "b", lamport: 3), recycled("t1", as: nextID, id: "r-b", device: "b"),
      ]

    #expect(LibraryState.replay(log).context(.default).openTasks.count == 1)
  }

  @Test("dropping it does not make another")
  func droppingMakesNoOther() throws {
    let events = try makeCommands().drop(taskID: TaskID("t1"), log: Self.log)

    #expect(LibraryState.replay(Self.log + events).context(.default).openTasks.isEmpty)
  }
}

@Suite("When the day is planned with ad hoc tasks")
struct AdHocPoolTests {
  static let base = [
    captured("t1", "write a blog post", lamport: 1), adHocSet("t1", lamport: 2),
    prioritized("t1", as: .important, lamport: 3),
    captured("t2", "tidy desk", lamport: 4), prioritized("t2", as: .critical, lamport: 5),
  ]

  @Test("they are candidates like any other task, ranked with them")
  func theyAreCandidates() {
    let day = plan(Self.base)

    #expect(day.candidates.map(\.task.title) == ["tidy desk", "write a blog post"])
  }

  @Test("one planned for the day is on the plan, not among the candidates")
  func onePlannedIsOnThePlan() {
    let log = Self.base + [scheduled("t1", on: "2026-10-19", lamport: 7)]

    let day = plan(log)

    #expect(day.entries.map(\.task.title) == ["write a blog post"])
    #expect(day.candidates.map(\.task.title) == ["tidy desk"])
  }

  @Test("one left over from an earlier day waits among the leftovers, not the candidates")
  func aLeftoverIsNotACandidate() {
    let log = Self.base + [scheduled("t1", on: "2026-10-12", lamport: 7)]

    #expect(plan(log).candidates.map(\.task.title) == ["tidy desk"])
    #expect(
      LibraryState.replay(log).carryOver(in: .default, today: monday).map(\.entry.task.title) == ["write a blog post"])
  }

  @Test("a delegated one, a someday one and a completed one are not candidates")
  func notAvailableOnesAreOut() {
    let log = Self.base + [delegated("t1", to: "Sam", followUp: "2026-11-30", lamport: 7)]
    #expect(plan(log).candidates.map(\.task.title) == ["tidy desk"])

    let someday = Self.base + [prioritized("t1", as: .someday, lamport: 7)]
    #expect(plan(someday).candidates.map(\.task.title) == ["tidy desk"])

    let done = Self.base + [completed("t1", on: "2026-10-19", lamport: 7)]
    #expect(plan(done).candidates.map(\.task.title) == ["tidy desk"])
  }

  @Test("a task in a project is a candidate like the others of it")
  func aTaskInAProjectIsACandidate() {
    let log = [
      captured("p", "blog", lamport: 1), captured("t1", "first", under: "p", lamport: 2),
      captured("t2", "write a blog post", under: "p", lamport: 3), adHocSet("t2", lamport: 4),
      prioritized("t2", as: .important, lamport: 5),
    ]

    #expect(Set(plan(log).candidates.map(\.task.title)) == ["first", "write a blog post"])
  }
}

@Suite("When an export holds ad hoc tasks")
struct AdHocExportTests {
  @Test("importing it into an empty library makes them ad hoc again")
  func importingMakesThemAdHocAgain() throws {
    let state = LibraryState.replay([captured("t1", "write a blog post", lamport: 1), adHocSet("t1")])

    let events = try makeCommands().importLibrary(state.export(), log: [])

    let imported = LibraryState.replay(events)
    #expect(imported.context(.default).openTasks.map(\.title) == ["write a blog post"])
    #expect(imported.context(.default).openTasks.allSatisfy { imported.isAdHoc($0.id) })
  }
}
