import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a project is created")
struct ProjectCreationReplayTests {
  @Test("it is listed, empty, after the projects created before it")
  func createdProjectsAreListedInCreationOrder() {
    let state = LibraryState.replay([
      projectCreated("p1", "Holiday", lamport: 1),
      projectCreated("p2", "Move house", kind: .sequential, lamport: 2),
    ])

    #expect(
      state.context(.default).projects == [project("p1", "Holiday"), project("p2", "Move house", kind: .sequential)])
  }

  @Test("creating it again under the same ID changes nothing")
  func recreatingAProjectIsIgnored() {
    let state = LibraryState.replay([
      projectCreated("p1", "Holiday", id: "e1", lamport: 1),
      projectCreated("p1", "Other", id: "e2", lamport: 2),
    ])

    #expect(state.context(.default).projects == [project("p1", "Holiday")])
  }
}

@Suite("When an inbox task is filed into a project")
struct TaskFilingReplayTests {
  static let log = [
    captured("t1", "book flights", lamport: 1),
    captured("t2", "buy milk", lamport: 2),
    projectCreated("p1", "Holiday", lamport: 3),
    moved("t1", to: "p1", lamport: 4),
  ]

  @Test("it leaves the inbox", .scenario("projects", "A filed task leaves the Inbox"))
  func filedTaskLeavesTheInbox() {
    #expect(LibraryState.replay(Self.log).context(.default).inbox == [item("t2", "buy milk")])
  }

  @Test("it shows in the project", .scenario("projects", "A filed task leaves the Inbox"))
  func filedTaskShowsInTheProject() {
    #expect(
      LibraryState.replay(Self.log).context(.default).projects == [
        project("p1", "Holiday", tasks: [item("t1", "book flights", in: "p1")])
      ])
  }

  @Test("it stays open")
  func filedTaskStaysOpen() {
    #expect(
      LibraryState.replay(Self.log).context(.default).openTasks == [
        item("t1", "book flights", in: "p1"), item("t2", "buy milk"),
      ])
  }

  @Test("it joins the end of the project's tasks", .scenario("projects", "Filed tasks keep their order"))
  func filedTasksKeepTheirFilingOrder() {
    let state = LibraryState.replay(Self.log + [moved("t2", to: "p1", lamport: 5)])

    #expect(state.context(.default).projects.first?.tasks.map(\.title) == ["book flights", "buy milk"])
  }

  @Test("filing it into another project moves it there", .scenario("projects", "Filed again elsewhere"))
  func refilingMovesTheTask() {
    let refiled = [projectCreated("p2", "Errands", lamport: 5), moved("t1", to: "p2", lamport: 6)]

    let state = LibraryState.replay(Self.log + refiled)

    #expect(
      state.context(.default).projects == [
        project("p1", "Holiday"),
        project("p2", "Errands", tasks: [item("t1", "book flights", in: "p2")]),
      ])
  }

  @Test("filing it again into the same project keeps its place")
  func refilingIntoTheSameProjectChangesNothing() {
    let refiled = [moved("t2", to: "p1", lamport: 5), moved("t1", to: "p1", id: "again", lamport: 6)]

    let state = LibraryState.replay(Self.log + refiled)

    #expect(state.context(.default).projects.first?.tasks.map(\.title) == ["book flights", "buy milk"])
  }

  @Test("completing it removes it from the project")
  func completingAFiledTaskRemovesIt() {
    let state = LibraryState.replay(Self.log + [completed("t1", lamport: 5)])

    #expect(state.context(.default).projects == [project("p1", "Holiday")])
    #expect(state.context(.default).openTasks == [item("t2", "buy milk")])
  }
}

@Suite("When a task cannot be filed")
struct IgnoredFilingReplayTests {
  @Test(
    "filing into a project that does not exist leaves the task in the inbox",
    .scenario("projects", "Filed into a project that is not there"))
  func filingIntoAnUnknownProjectIsIgnored() {
    let state = LibraryState.replay([captured("t1", "book flights", lamport: 1), moved("t1", to: "p9", lamport: 2)])

    #expect(state.context(.default).inbox == [item("t1", "book flights")])
  }

  @Test("filing a task that is not open changes no project")
  func filingAClosedTaskIsIgnored() {
    let state = LibraryState.replay([
      captured("t1", "book flights", lamport: 1),
      completed("t1", lamport: 2),
      projectCreated("p1", "Holiday", lamport: 3),
      moved("t1", to: "p1", lamport: 4),
    ])

    #expect(state.context(.default).projects == [project("p1", "Holiday")])
    #expect(state.context(.default).openTasks == [])
  }
}

@Suite("When a project is completed")
struct ProjectCompletionReplayTests {
  static let log = [
    captured("t1", "book flights", lamport: 1),
    captured("t2", "buy milk", lamport: 2),
    projectCreated("p1", "Holiday", lamport: 3),
    moved("t1", to: "p1", lamport: 4),
    projectCompleted("p1", lamport: 5),
  ]

  @Test("it leaves the projects list")
  func completedProjectIsNotListed() {
    #expect(LibraryState.replay(Self.log).context(.default).projects == [])
  }

  @Test("its open tasks are no longer open")
  func completedProjectClosesItsTasks() {
    #expect(LibraryState.replay(Self.log).context(.default).openTasks == [item("t2", "buy milk")])
  }

  @Test(
    "a task filed into it afterwards stays where it was",
    .scenario("projects", "Filed into a project that is not there"))
  func filingIntoACompletedProjectIsIgnored() {
    let state = LibraryState.replay(Self.log + [moved("t2", to: "p1", lamport: 6)])

    #expect(state.context(.default).inbox == [item("t2", "buy milk")])
  }
}

@Suite("When project events arrive in any order")
struct ProjectReplayOrderTests {
  static let log = [
    captured("t1", "book flights", device: "mac", lamport: 1),
    captured("t2", "pack", device: "air", lamport: 1),
    projectCreated("p1", "Holiday", kind: .sequential, device: "mac", lamport: 2),
    moved("t2", to: "p1", device: "air", lamport: 3),
    moved("t1", to: "p1", device: "mac", lamport: 3),
  ]

  @Test("replay gives the same state", arguments: [[0, 1, 2, 3, 4], [4, 3, 2, 1, 0], [2, 4, 0, 3, 1]])
  func anyArrivalOrderReplaysToTheSameState(order: [Int]) {
    let state = LibraryState.replay(order.map { Self.log[$0] })

    // Same lamport: device ID breaks the tie, "air" before "mac".
    #expect(state.context(.default).projects.first?.tasks.map(\.title) == ["pack", "book flights"])
  }
}

@Suite("Next actions of a project")
struct NextActionTests {
  static func moveHouse(_ kind: ProjectKind, tasks: Int = 2) -> ContextState {
    let titles = ["find a flat", "sign the lease"].prefix(tasks)
    var log = [projectCreated("p1", "Move house", kind: kind, lamport: 1)]
    for (index, title) in titles.enumerated() {
      log += [
        captured("t\(index + 1)", title, lamport: UInt64(2 * index + 2)),
        moved("t\(index + 1)", to: "p1", lamport: UInt64(2 * index + 3)),
      ]
    }
    return LibraryState.replay(log).context(.default)
  }

  @Test("in a parallel project, every open task is one", .scenario("projects", "Parallel"))
  func parallelProjectOffersEveryTask() {
    #expect(Self.moveHouse(.parallel).nextActions(of: TaskID("p1")).map(\.id.rawValue) == ["t1", "t2"])
  }

  @Test("in a sequential project, only the first open task is one", .scenario("projects", "Sequential"))
  func sequentialProjectOffersTheFirstTask() {
    #expect(Self.moveHouse(.sequential).nextActions(of: TaskID("p1")).map(\.id.rawValue) == ["t1"])
  }

  @Test("an empty project has none", .scenario("projects", "Empty"), arguments: [ProjectKind.parallel, .sequential])
  func emptyProjectOffersNothing(kind: ProjectKind) {
    #expect(Self.moveHouse(kind, tasks: 0).nextActions(of: TaskID("p1")) == [])
  }
}
