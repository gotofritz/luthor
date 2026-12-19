import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("When the window opens")
struct NavigationStartTests {
  @Test("the inbox section is shown", .scenario("navigation", "Opening"))
  func windowOpensOnTheInbox() {
    let (library, _) = makeInbox()

    #expect(library.section == .inbox)
  }

  @Test(
    "the sections are the inbox, projects, priorities, today, the calendar, the review, the weekly review, tags and settings",
    .scenario("navigation", "The views")
  )
  func sectionsAreInboxProjectsPrioritiesTodayCalendarReviewWeeklyReviewTagsSettings() {
    #expect(
      NavigationSection.allCases == [
        .inbox, .projects, .priorities, .today, .calendar, .review, .weeklyReview, .tags, .settings,
      ])
  }
}

@MainActor
@Suite("When another section is picked")
struct NavigationSectionTests {
  static let log = [
    captured("t1", "buy milk", lamport: 1),
    captured("t2", "find a flat", lamport: 2),
    projectCreated("p1", "Move house", lamport: 3),
    moved("t2", to: "p1", lamport: 4),
    prioritized("t1", as: .critical, lamport: 5),
  ]

  @Test("picking the projects shows no project yet", .scenario("navigation", "No project at first"))
  func projectsStartWithNoProjectOpen() {
    let (library, _) = makeInbox(Self.log)

    library.show(.projects)

    #expect(library.section == .projects)
    #expect(library.path == [])
    #expect(library.columns.first?.entries.map(\.id) == ["project-p1"])
  }

  @Test("opening a project shows the projects section", .scenario("navigation", "Opening a project"))
  func openingAProjectShowsProjects() {
    let (library, _) = makeInbox(Self.log)

    library.open(.project(TaskID("p1")))

    #expect(library.section == .projects)
  }

  @Test("opening the inbox shows the inbox section", .scenario("navigation", "Opening the inbox"))
  func openingTheInboxShowsTheInbox() {
    let (library, _) = makeInbox(Self.log)
    library.open(.project(TaskID("p1")))

    library.open(.inbox)

    #expect(library.section == .inbox)
  }

  @Test("leaving the projects closes the open project", .scenario("navigation", "Leaving the projects"))
  func leavingProjectsClosesTheProject() {
    let (library, _) = makeInbox(Self.log)
    library.open(.project(TaskID("p1")))

    library.show(.inbox)

    #expect(library.sidebarSelection == .inbox)
    // t1 is prioritised but filed in no project, so it stays in the inbox; t2 is filed.
    #expect(library.tasks.map(\.id.rawValue) == ["t1"])
  }

  @Test("the selection is cleared", .scenario("navigation", "Picking a view clears the selection"))
  func pickingASectionClearsTheSelection() {
    let (library, _) = makeInbox(Self.log)
    library.selection = TaskID("t1")

    library.show(.priorities)

    #expect(library.selection == nil)
  }

  @Test("switching context shows the inbox section", .scenario("navigation", "Switching context"))
  func switchingContextShowsTheInbox() {
    let (library, _) = makeInbox(Self.log + [contextCreated("v1", "Work", lamport: 6)])
    library.show(.priorities)

    library.showContext(ContextID("v1"))

    #expect(library.section == .inbox)
  }
}

@MainActor
@Suite("When priorities are picked")
struct PriorityPickTests {
  static let log = [
    captured("t1", "low", lamport: 1),
    captured("t2", "urgent", lamport: 2),
    captured("t3", "later", lamport: 3),
    captured("t4", "unranked", lamport: 4),
    prioritized("t1", as: .optional, lamport: 5),
    prioritized("t2", as: .critical, lamport: 6),
    prioritized("t3", as: .someday, lamport: 7),
  ]

  @Test("none picked lists nothing", .scenario("navigation", "None picked"))
  func noPriorityPickedListsNothing() {
    let (library, _) = makeInbox(Self.log)

    library.show(.priorities)

    #expect(library.selectedPriorities == [])
    #expect(library.tasks == [])
  }

  @Test("picking one lists its tasks", .scenario("navigation", "Picking one"))
  func pickingOneListsItsTasks() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)

    library.togglePriority(.critical)

    #expect(library.selectedPriorities == [.critical])
    #expect(library.tasks == [item("t2", "urgent", priority: .critical)])
  }

  @Test(
    "picking a second keeps the first, and the most urgent are listed first",
    .scenario("navigation", "Picking a second"))
  func pickingASecondAddsToTheFirst() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)
    library.togglePriority(.optional)

    library.togglePriority(.critical)

    #expect(library.selectedPriorities == [.optional, .critical])
    #expect(library.tasks.map(\.id.rawValue) == ["t2", "t1"])
  }

  @Test("picking a picked one drops it", .scenario("navigation", "Picking again"))
  func pickingAgainDropsIt() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)
    library.togglePriority(.optional)
    library.togglePriority(.critical)

    library.togglePriority(.optional)

    #expect(library.selectedPriorities == [.critical])
    #expect(library.tasks.map(\.id.rawValue) == ["t2"])
  }

  @Test(
    "selecting priorities replaces the ones picked, as a plain click does",
    .scenario("navigation", "Selecting replaces"))
  func selectingReplacesThePicked() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)
    library.togglePriority(.optional)
    library.togglePriority(.critical)

    library.selectPriorities([.someday])

    #expect(library.selectedPriorities == [.someday])
    #expect(library.tasks.map(\.id.rawValue) == ["t3"])
  }

  @Test("selecting a range picks all of it, as a shift-click does", .scenario("navigation", "Selecting a range"))
  func selectingARangePicksAllOfIt() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)

    library.selectPriorities([.critical, .important, .optional])

    #expect(library.tasks.map(\.id.rawValue) == ["t2", "t1"])
  }

  @Test("selecting nothing lists nothing", .scenario("navigation", "Selecting nothing"))
  func selectingNothingListsNothing() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)
    library.togglePriority(.critical)

    library.selectPriorities([])

    #expect(library.tasks == [])
  }

  @Test("no priority lists the tasks that have none, after the others", .scenario("navigation", "No priority"))
  func noPriorityListsTheUnprioritised() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)

    library.togglePriority(nil)

    #expect(library.selectedPriorities == [nil])
    #expect(library.tasks == [item("t4", "unranked")])

    library.togglePriority(.critical)

    #expect(library.tasks.map(\.id.rawValue) == ["t2", "t4"])
  }

  @Test("the rows are the priorities, most urgent first, then no priority", .scenario("navigation", "The rows"))
  func rowsEndWithNoPriority() {
    #expect(LibraryViewModel.priorityRows == [.critical, .important, .optional, .someday, nil])
  }

  @Test(
    "the tasks are next actions unless a project holds them back", .scenario("navigation", "Next actions in the lists"))
  func priorityTasksKnowTheirNextActions() {
    let (library, _) = makeInbox(
      Self.log + [
        captured("t5", "first step", lamport: 8),
        captured("t6", "second step", lamport: 9),
        projectCreated("p1", "Move house", kind: .sequential, lamport: 10),
        moved("t5", to: "p1", lamport: 11),
        moved("t6", to: "p1", lamport: 12),
        prioritized("t5", as: .critical, lamport: 13),
        prioritized("t6", as: .critical, lamport: 14),
      ])
    library.show(.priorities)

    library.togglePriority(.critical)

    #expect(library.nextActions == [TaskID("t2"), TaskID("t5")])
  }

  @Test("a task completed from the list leaves it", .scenario("navigation", "Completing from the list"))
  func completingAPriorityTaskRemovesIt() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)
    library.togglePriority(.critical)
    library.moveSelection(by: 1)

    library.completeSelected()

    #expect(library.tasks == [])
  }
}

@MainActor
@Suite("When a task is given a priority")
struct PrioritizeViewModelTests {
  @Test("it carries the priority, and the event is written; the task stays in the inbox")
  func prioritizeWritesTheEvent() {
    let (library, log) = makeInbox([captured("t1", "buy milk", lamport: 1)])

    library.prioritize(TaskID("t1"), as: .important)

    #expect(log.events.last == prioritized("t1", as: .important, id: "id-1", lamport: 2))
    #expect(library.tasks == [item("t1", "buy milk", priority: .important)])
    library.show(.priorities)
    library.togglePriority(.important)
    #expect(library.tasks == [item("t1", "buy milk", priority: .important)])
  }

  @Test("the selected task takes it")
  func prioritizeSelectedUsesTheSelection() {
    let (library, _) = makeInbox([captured("t1", "buy milk", lamport: 1)])
    library.selection = TaskID("t1")

    library.prioritizeSelected(as: .critical)

    library.show(.priorities)
    library.togglePriority(.critical)
    #expect(library.tasks.first?.priority == .critical)
  }

  @Test("with nothing selected nothing is written")
  func prioritizeSelectedWithoutSelectionWritesNothing() {
    let (library, log) = makeInbox([captured("t1", "buy milk", lamport: 1)])

    library.prioritizeSelected(as: .critical)

    #expect(log.events == [captured("t1", "buy milk", lamport: 1)])
  }

  @Test("clearing it removes the priority")
  func clearingRemovesThePriority() {
    let (library, _) = makeInbox([captured("t1", "buy milk", lamport: 1), prioritized("t1", as: .critical)])

    library.prioritize(TaskID("t1"), as: nil)

    #expect(library.tasks.first?.priority == nil)
  }

  @Test("a task prioritised in the list drops out of a list that no longer matches")
  func reprioritisingLeavesTheShownPriority() {
    let (library, _) = makeInbox([captured("t1", "buy milk", lamport: 1), prioritized("t1", as: .critical)])
    library.show(.priorities)
    library.togglePriority(.critical)

    library.prioritize(TaskID("t1"), as: .optional)

    #expect(library.tasks == [])
  }
}

@MainActor
@Suite("When a task is given an estimate")
struct EstimateViewModelTests {
  @Test("it carries the estimate, and the event is written; the task stays in the inbox")
  func estimateWritesTheEvent() {
    let (library, log) = makeInbox([captured("t1", "buy milk", lamport: 1)])

    library.estimate(TaskID("t1"), as: 15)

    #expect(log.events.last == estimated("t1", as: 15, id: "id-1", lamport: 2))
    #expect(library.tasks == [item("t1", "buy milk", estimate: 15)])
  }

  @Test("the selected task takes it")
  func estimateSelectedUsesTheSelection() {
    let (library, log) = makeInbox([captured("t1", "buy milk", lamport: 1)])
    library.selection = TaskID("t1")

    library.estimateSelected(as: 30)

    #expect(log.events.last == estimated("t1", as: 30, id: "id-1", lamport: 2))
  }

  @Test("with nothing selected nothing is written")
  func estimateSelectedWithoutSelectionWritesNothing() {
    let (library, log) = makeInbox([captured("t1", "buy milk", lamport: 1)])

    library.estimateSelected(as: 30)

    #expect(log.events == [captured("t1", "buy milk", lamport: 1)])
  }

  @Test("clearing it removes the estimate, and returns an unfiled task to the inbox")
  func clearingRemovesTheEstimate() {
    let (library, _) = makeInbox([captured("t1", "buy milk", lamport: 1), estimated("t1", as: 15)])

    library.estimate(TaskID("t1"), as: nil)

    #expect(library.tasks == [item("t1", "buy milk")])
  }
}
