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

@Suite("When a log holds the old ad hoc flag")
struct AdHocFlagTests {
  static let blog = [captured("t1", "write a blog post", lamport: 1)]

  @Test("it is a flag on the task, taken back by clearing it")
  func itIsAFlag() {
    let flagged = LibraryState.replay(Self.blog + [adHocSet("t1")])
    let cleared = LibraryState.replay(Self.blog + [adHocSet("t1"), adHocSet("t1", false, lamport: 3)])

    #expect(flagged.isAdHoc(TaskID("t1")))
    #expect(!cleared.isAdHoc(TaskID("t1")))
  }

  @Test("the task shows as a series, and as an ordinary one once the flag is cleared")
  func itShowsAsASeries() {
    #expect(LibraryState.replay(Self.blog + [adHocSet("t1")]).mode(of: TaskID("t1")) == .series)
    #expect(
      LibraryState.replay(Self.blog + [adHocSet("t1"), adHocSet("t1", false, lamport: 3)]).mode(of: TaskID("t1"))
        == .standalone)
  }

  @Test("undo puts the flag back as it was")
  func undoPutsTheFlagBack() {
    let state = LibraryState.replay(Self.blog)
    let step = state.undoStep(for: [.taskAdHocSet(TaskAdHocSet(taskID: TaskID("t1"), isAdHoc: true))])

    #expect(step?.backward == [.taskAdHocSet(TaskAdHocSet(taskID: TaskID("t1"), isAdHoc: false))])
  }

  @Test("an old log that recycled the task has one next task, even when two devices completed it")
  func twoDevicesMakeOne() {
    let log =
      Self.blog + [
        adHocSet("t1"),
        completed("t1", id: "c-a", device: "a", lamport: 3), recycled("t1", as: nextID, id: "r-a", device: "a"),
        completed("t1", id: "c-b", device: "b", lamport: 3), recycled("t1", as: nextID, id: "r-b", device: "b"),
      ]

    #expect(LibraryState.replay(log).context(.default).openTasks.count == 1)
  }

  @Test("the next one an old log made keeps the project and has no day")
  func theNextOneKeepsTheProject() {
    let log = [
      captured("p", "blog", lamport: 1), captured("t1", "write a blog post", under: "p", lamport: 2),
      adHocSet("t1", lamport: 3), completed("t1", on: "2026-10-19", lamport: 4), recycled("t1", as: nextID, lamport: 5),
    ]

    let state = LibraryState.replay(log)
    #expect(state.context(.default).openTasks.first { $0.id == TaskID(nextID) }?.parentID == TaskID("p"))
    #expect(state.isAdHoc(TaskID(nextID)))
    #expect(state.dueDate(of: TaskID(nextID)) == nil)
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
