import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let today = date("2026-10-21")

@MainActor
private func makeLibrary(_ events: [EventEnvelope]) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    context: .default, today: { today })
  library.reload()
  return library
}

/// "Move house" holds "pack boxes" (open), "book a van" (done today) and "sell the sofa" (done 20 days ago), and the
/// sub-project "Garage" with "clear shelves" (done yesterday). "Loose" is a task of no project, done today.
private let houseLog = [
  projectCreated("p1", "Move house", on: "2026-10-12", lamport: 1),
  captured("t1", "pack boxes", lamport: 2), moved("t1", to: "p1", lamport: 3),
  captured("t2", "book a van", lamport: 4), moved("t2", to: "p1", lamport: 5),
  completed("t2", on: "2026-10-21", lamport: 6),
  captured("t3", "sell the sofa", lamport: 7), moved("t3", to: "p1", lamport: 8),
  completed("t3", on: "2026-10-01", lamport: 9),
  projectCreated("p2", "Garage", on: "2026-10-12", lamport: 10), moved("p2", to: "p1", lamport: 11),
  captured("t4", "clear shelves", lamport: 12), moved("t4", to: "p2", lamport: 13),
  completed("t4", on: "2026-10-20", lamport: 14),
  captured("t5", "loose", lamport: 15), completed("t5", on: "2026-10-21", lamport: 16),
]

@MainActor
@Suite("When the weekly review shows a project's tasks")
struct WeeklyReviewCompletedTests {
  @Test("completed tasks are hidden until a window is chosen there", .scenario("list-views", "Hidden in a view"))
  func hiddenUntilChosen() {
    let library = makeLibrary(houseLog)

    library.show(.weeklyReview)

    #expect(library.tasks.map(\.title) == ["pack boxes"])
    #expect(library.completedTaskIDs.isEmpty)
  }

  @Test(
    "choosing all lists the completed tasks of the project and its sub-projects, after the open ones",
    .scenario("list-views", "All in a project"))
  func allListsTheCompletedTasks() {
    let library = makeLibrary(houseLog)
    library.show(.weeklyReview)

    library.completedWindow = .all

    #expect(library.tasks.map(\.title).first == "pack boxes")
    #expect(Set(library.tasks.map(\.title)) == ["pack boxes", "book a van", "sell the sofa", "clear shelves"])
    #expect(library.completedTaskIDs == Set(["t2", "t3", "t4"].map(TaskID.init)))
  }

  @Test("a task of no project is not listed", .scenario("list-views", "A loose task"))
  func aLooseTaskIsNotListed() {
    let library = makeLibrary(houseLog)
    library.show(.weeklyReview)

    library.completedWindow = .all

    #expect(!library.tasks.map(\.title).contains("loose"))
  }

  @Test("a window narrows them to the days chosen", .scenario("list-views", "A window narrows them"))
  func aWindowNarrowsThem() {
    let library = makeLibrary(houseLog)
    library.show(.weeklyReview)

    library.completedWindow = .past3Days

    #expect(library.completedTaskIDs == Set(["t2", "t4"].map(TaskID.init)))
  }

  @Test("completed tasks listed there are not next actions", .scenario("list-views", "Not next actions"))
  func completedTasksAreNotNextActions() {
    let library = makeLibrary(houseLog)
    library.show(.weeklyReview)

    library.completedWindow = .all

    #expect(library.nextActions == [TaskID("t1")])
  }
}

@MainActor
@Suite("When the completed tasks are shown in one view")
struct CompletedWindowIsPerViewTests {
  @Test("the other views keep theirs", .scenario("list-views", "Other views keep theirs"))
  func theOtherViewsKeepTheirs() {
    let library = makeLibrary(houseLog)
    library.show(.weeklyReview)

    library.completedWindow = .all
    library.show(.inbox)

    #expect(library.completedWindow == .none)
    #expect(!library.showCompleted)
    #expect(library.completedTaskIDs.isEmpty)
  }

  @Test("each view remembers its own when it is shown again", .scenario("list-views", "Each view remembers"))
  func eachViewRemembersItsOwn() {
    let library = makeLibrary(houseLog)
    library.completedWindow = .pastWeek
    library.show(.weeklyReview)
    library.completedWindow = .all
    library.show(.priorities)
    library.completedWindow = .none

    library.show(.inbox)
    #expect(library.completedWindow == .pastWeek)
    library.show(.weeklyReview)
    #expect(library.completedWindow == .all)
    library.show(.priorities)
    #expect(library.completedWindow == .none)
  }

  @Test("the inbox and the projects keep theirs apart", .scenario("list-views", "The inbox and the projects"))
  func inboxAndProjectsApart() {
    let library = makeLibrary(houseLog)
    library.show(.inbox)
    library.completedWindow = .all

    library.show(.projects)

    #expect(library.completedWindow == .none)
    #expect(library.completedProjectIDs.isEmpty)
  }
}

@MainActor
@Suite("When a header chooses the completed tasks of a view")
struct CompletedWindowChoiceTests {
  @Test(
    "the choice is reported for the app to keep, with every view's", .scenario("list-views", "The choice is reported"))
  func theChoiceIsReported() {
    let library = makeLibrary(houseLog)
    var kept: [String: CompletedWindow] = [:]
    library.onCompletedWindowsChanged = { kept = $0 }

    library.setCompletedWindow(.all, ofList: library.taskListID)
    library.setCompletedWindow(.pastWeek, ofList: LibraryViewModel.prioritiesListID)

    #expect(kept == ["tasks-inbox": .all, "priorities": .pastWeek])
  }

  @Test("none is the default, so it is not kept", .scenario("list-views", "None is not kept"))
  func noneIsNotKept() {
    let library = makeLibrary(houseLog)
    var kept: [String: CompletedWindow] = ["x": .all]
    library.onCompletedWindowsChanged = { kept = $0 }

    library.setCompletedWindow(.all, ofList: library.taskListID)
    library.setCompletedWindow(.none, ofList: library.taskListID)

    #expect(kept.isEmpty)
  }

  @Test("a view starts with the choice it was kept with", .scenario("list-views", "A kept choice"))
  func aViewStartsWithTheKeptChoice() {
    let library = LibraryViewModel(
      log: InMemoryEventLog(houseLog), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      context: .default, today: { today }, completedWindows: ["tasks-weeklyReview": .all])
    library.reload()

    #expect(library.completedWindow == .none)
    library.show(.weeklyReview)
    #expect(library.completedWindow == .all)
    #expect(library.completedTaskIDs == Set(["t2", "t3", "t4"].map(TaskID.init)))
  }

  @Test("all the columns of the projects are one view", .scenario("list-views", "The columns of the projects"))
  func theProjectColumnsAreOneView() {
    let library = makeLibrary(houseLog)

    library.setCompletedWindow(.pastWeek, ofList: "top")

    #expect(library.completedWindow(ofList: "project-p1") == .pastWeek)
    #expect(library.completedWindow(ofList: "tasks-inbox") == .none)
  }

  @Test(
    "only the lists that can show completed tasks offer a window", .scenario("list-views", "Which lists offer a window")
  )
  func onlySomeListsOfferAWindow() {
    let library = makeLibrary(houseLog)

    for listID in ["tasks-inbox", "top", "project-p1", "priorities", "tasks-weeklyReview"] {
      #expect(library.listsCompleted(ofList: listID), "\(listID)")
    }
    for listID in ["candidates", "review-done", "review-notdone", "review-projects", "tasks-tags", "tasks-calendar"] {
      #expect(!library.listsCompleted(ofList: listID), "\(listID)")
    }
  }
}
