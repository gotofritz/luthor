import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

/// Today is 2026-10-19. "milk" was done today, "bank" 2 days ago, "post" 5 days ago, "tax" 20 days ago, and
/// "old" was done before the day was kept.
private let windowLog = [
  captured("t1", "milk", lamport: 1), completed("t1", on: "2026-10-19", lamport: 2),
  captured("t2", "bank", lamport: 3), completed("t2", on: "2026-10-17", lamport: 4),
  captured("t3", "post", lamport: 5), completed("t3", on: "2026-10-14", lamport: 6),
  captured("t4", "tax", lamport: 7), completed("t4", on: "2026-09-29", lamport: 8),
  captured("t5", "old", lamport: 9), completed("t5", lamport: 10),
  captured("t6", "open", lamport: 11),
]

@MainActor
private func listed(_ window: CompletedWindow) -> Set<TaskID> {
  let (library, _) = makeInbox(windowLog)
  library.completedWindow = window
  return library.completedTaskIDs
}

@MainActor
@Suite("When the completed tasks of a list are narrowed to a stretch of days")
struct CompletedWindowTests {
  @Test("all lists every completed task, those with no day too", .scenario("list-views", "All"))
  func all() {
    #expect(listed(.all) == Set(["t1", "t2", "t3", "t4", "t5"].map(TaskID.init)))
  }

  @Test("the past day lists what was done today and yesterday", .scenario("list-views", "The past day"))
  func pastDay() {
    #expect(listed(.pastDay) == Set([TaskID("t1")]))
  }

  @Test("the past 3 days lists what was done within three days", .scenario("list-views", "The past 3 days"))
  func past3Days() {
    #expect(listed(.past3Days) == Set(["t1", "t2"].map(TaskID.init)))
  }

  @Test("the past week lists what was done within seven days", .scenario("list-views", "The past week"))
  func pastWeek() {
    #expect(listed(.pastWeek) == Set(["t1", "t2", "t3"].map(TaskID.init)))
  }

  @Test("none lists no completed task, though completed tasks are shown", .scenario("list-views", "None"))
  func none() {
    #expect(listed(.none).isEmpty)
  }

  @Test("the open tasks stay in every case", .scenario("list-views", "Open tasks stay"))
  func openTasksStay() {
    let (library, _) = makeInbox(windowLog)
    library.completedWindow = .past3Days
    library.completedWindow = .none

    #expect(library.tasks.map(\.title) == ["open"])
  }

  @Test(
    "completed tasks are hidden until a window is chosen, and choosing one shows them",
    .scenario("list-views", "Hidden until chosen"))
  func hiddenUntilChosen() {
    let (library, _) = makeInbox(windowLog)

    #expect(library.completedWindow == .none)
    #expect(!library.showCompleted)
    #expect(library.completedTaskIDs.isEmpty)

    library.completedWindow = .pastWeek

    #expect(library.showCompleted)
    #expect(library.completedTaskIDs.count == 3)
  }

  @Test("turning completed tasks on shows all of them, and off hides them", .scenario("list-views", "Show completed"))
  func showCompletedStillWorks() {
    let (library, _) = makeInbox(windowLog)

    library.showCompleted = true
    #expect(library.completedWindow == .all)

    library.showCompleted = false
    #expect(library.completedWindow == .none)
  }
}

@MainActor
@Suite("When the old completions are dated from the settings")
struct DateOldCompletionsViewModelTests {
  @Test(
    "a completion with no day is listed in the past 3 days afterwards, and only then",
    .scenario("list-views", "Dated completions"))
  func datedCompletionsAreListed() {
    let (library, _) = makeInbox([captured("t1", "old", lamport: 1), completed("t1", lamport: 2)])
    library.completedWindow = .past3Days
    #expect(library.completedTaskIDs.isEmpty)

    library.dateOldCompletions()

    #expect(library.completedTaskIDs == [TaskID("t1")])
  }
}
