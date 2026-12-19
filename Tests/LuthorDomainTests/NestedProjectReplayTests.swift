import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a project is created under another")
struct SubprojectCreationReplayTests {
  @Test("it is nested in it, after the children added before it")
  func createdSubprojectJoinsTheEndOfTheParent() {
    let state = LibraryState.replay([
      projectCreated("p1", "Home", lamport: 1),
      captured("t1", "clear the attic", lamport: 2),
      moved("t1", to: "p1", lamport: 3),
      projectCreated("p2", "Kitchen", under: "p1", lamport: 4),
    ])

    #expect(
      state.context(.default).projects == [
        project("p1", "Home", children: [.task(item("t1", "clear the attic", in: "p1")), sub("p2")]),
        project("p2", "Kitchen", under: "p1"),
      ])
  }

  @Test("under a project that is not active, it is top-level")
  func createdUnderAnUnknownProjectIsTopLevel() {
    let state = LibraryState.replay([projectCreated("p2", "Kitchen", under: "p9", lamport: 1)])

    #expect(state.context(.default).projects == [project("p2", "Kitchen")])
  }

  @Test("under a project of another context, it is top-level")
  func createdUnderAProjectOfAnotherContextIsTopLevel() {
    let state = LibraryState.replay([
      contextCreated("v1", "Work", lamport: 1),
      projectCreated("p1", "Home", lamport: 2),
      projectCreated("p2", "Q4 plan", under: "p1", context: "v1", lamport: 3),
    ])

    #expect(state.context(.default).projects == [project("p1", "Home")])
    #expect(state.context(ContextID("v1")).projects == [project("p2", "Q4 plan", context: "v1")])
  }
}

@Suite("When a project is moved into another")
struct NestingReplayTests {
  static let log = [
    projectCreated("p1", "Home", lamport: 1),
    projectCreated("p2", "Kitchen", lamport: 2),
    projectCreated("p3", "Tap", lamport: 3),
    nested("p2", under: "p1", lamport: 4),
  ]

  @Test("it is nested in it and no longer top-level", .scenario("projects", "Nested"))
  func nestedProjectIsAChildOfItsParent() {
    let context = LibraryState.replay(Self.log).context(.default)

    #expect(context.topLevelProjects.map(\.id) == [TaskID("p1"), TaskID("p3")])
    #expect(context.subprojects(of: TaskID("p1")).map(\.id) == [TaskID("p2")])
    #expect(context.projects.first { $0.id == TaskID("p2") }?.parentID == TaskID("p1"))
  }

  @Test("it can be nested to any depth", .scenario("projects", "Any depth"))
  func projectsNestToAnyDepth() {
    let context = LibraryState.replay(Self.log + [nested("p3", under: "p2", lamport: 5)]).context(.default)

    #expect(context.topLevelProjects.map(\.id) == [TaskID("p1")])
    #expect(context.subprojects(of: TaskID("p2")).map(\.id) == [TaskID("p3")])
  }

  @Test("moving it under another parent takes it out of the first")
  func renestingMovesTheProject() {
    let context = LibraryState.replay(Self.log + [nested("p2", under: "p3", lamport: 5)]).context(.default)

    #expect(context.subprojects(of: TaskID("p1")) == [])
    #expect(context.subprojects(of: TaskID("p3")).map(\.id) == [TaskID("p2")])
  }

  @Test("moving it to the top makes it top-level again", .scenario("projects", "Back to the top"))
  func unnestingMakesItTopLevel() {
    let context = LibraryState.replay(Self.log + [nested("p2", under: nil, lamport: 5)]).context(.default)

    #expect(context.topLevelProjects.map(\.id) == [TaskID("p1"), TaskID("p2"), TaskID("p3")])
    #expect(context.projects.first { $0.id == TaskID("p1") }?.children == [])
  }

  @Test("nesting it again under the same parent keeps its place")
  func renestingUnderTheSameParentChangesNothing() {
    let log =
      Self.log + [
        nested("p3", under: "p1", lamport: 5),
        nested("p2", under: "p1", id: "again", lamport: 6),
      ]

    let context = LibraryState.replay(log).context(.default)

    #expect(context.subprojects(of: TaskID("p1")).map(\.id) == [TaskID("p2"), TaskID("p3")])
  }
}

@Suite("When a nesting cannot apply")
struct IgnoredNestingReplayTests {
  static let log = [
    projectCreated("p1", "Home", lamport: 1),
    projectCreated("p2", "Kitchen", under: "p1", lamport: 2),
  ]

  @Test(
    "the tree stays as it was",
    arguments: [
      nested("p1", under: "p1", lamport: 3),
      nested("p1", under: "p2", lamport: 3),
      nested("p1", under: "p9", lamport: 3),
      nested("p9", under: "p1", lamport: 3),
    ])
  func impossibleNestingIsIgnored(event: EventEnvelope) {
    let state = LibraryState.replay(Self.log + [event])

    #expect(state.export() == LibraryState.replay(Self.log).export())
    #expect(state.ignoredEventCount == 1)
  }

  @Test("a parent in another context is ignored")
  func nestingAcrossContextsIsIgnored() {
    let log =
      Self.log + [
        contextCreated("v1", "Work", lamport: 3),
        projectCreated("p3", "Q4 plan", context: "v1", lamport: 4),
      ]

    let state = LibraryState.replay(log + [nested("p3", under: "p1", lamport: 5)])

    #expect(state.export() == LibraryState.replay(log).export())
    #expect(state.ignoredEvents == [.invalidPlacement: 1])
  }

  @Test("a completed parent is ignored")
  func nestingUnderACompletedProjectIsIgnored() {
    let log = Self.log + [projectCreated("p3", "Garden", lamport: 3), projectCompleted("p1", lamport: 4)]

    let state = LibraryState.replay(log + [nested("p3", under: "p1", lamport: 5)])

    #expect(state.export() == LibraryState.replay(log).export())
    #expect(state.ignoredEvents == [.invalidPlacement: 1])
  }
}

@Suite("When two devices nest two projects under each other")
struct ConcurrentNestingReplayTests {
  static let log = [
    projectCreated("p1", "Home", lamport: 1),
    projectCreated("p2", "Kitchen", lamport: 2),
    nested("p2", under: "p1", device: "air", lamport: 3),
    nested("p1", under: "p2", device: "mac", lamport: 3),
  ]

  @Test(
    "the first in replay order wins, whatever the arrival order", .scenario("projects", "A cycle from two devices"),
    arguments: [[0, 1, 2, 3], [3, 2, 1, 0], [1, 3, 0, 2]])
  func cycleIsBrokenDeterministically(order: [Int]) {
    let context = LibraryState.replay(order.map { Self.log[$0] }).context(.default)

    // Same lamport: device ID breaks the tie, "air" before "mac".
    #expect(context.topLevelProjects.map(\.id) == [TaskID("p1")])
    #expect(context.subprojects(of: TaskID("p1")).map(\.id) == [TaskID("p2")])
  }
}

@Suite("When a task is filed into a sub-project")
struct SubprojectFilingReplayTests {
  @Test("it is a child of the sub-project, not of its parent")
  func filedTaskBelongsToTheSubproject() {
    let state = LibraryState.replay([
      projectCreated("p1", "Home", lamport: 1),
      projectCreated("p2", "Kitchen", under: "p1", lamport: 2),
      captured("t1", "replace the tap", lamport: 3),
      moved("t1", to: "p2", lamport: 4),
    ])

    #expect(
      state.context(.default).projects == [
        project("p1", "Home", children: [sub("p2")]),
        project("p2", "Kitchen", under: "p1", tasks: [item("t1", "replace the tap", in: "p2")]),
      ])
  }
}

@Suite("When a project with sub-projects is completed")
struct NestedCompletionReplayTests {
  static let log = [
    projectCreated("p1", "Home", lamport: 1),
    projectCreated("p2", "Kitchen", under: "p1", lamport: 2),
    projectCreated("p3", "Tap", under: "p2", lamport: 3),
    captured("t1", "clear the attic", lamport: 4),
    captured("t2", "buy a washer", lamport: 5),
    captured("t3", "buy milk", lamport: 6),
    moved("t1", to: "p1", lamport: 7),
    moved("t2", to: "p3", lamport: 8),
  ]

  @Test(
    "its sub-projects and their open tasks are gone, all the way down",
    .scenario("projects", "Completed with its subtree"))
  func completingAProjectCompletesItsSubtree() {
    let context = LibraryState.replay(Self.log + [projectCompleted("p1", lamport: 9)]).context(.default)

    #expect(context.projects == [])
    #expect(context.openTasks == [item("t3", "buy milk")])
  }

  @Test("completing a sub-project leaves its parent, without it")
  func completingASubprojectLeavesTheParent() {
    let context = LibraryState.replay(Self.log + [projectCompleted("p2", lamport: 9)]).context(.default)

    #expect(context.projects == [project("p1", "Home", tasks: [item("t1", "clear the attic", in: "p1")])])
    #expect(context.openTasks == [item("t1", "clear the attic", in: "p1"), item("t3", "buy milk")])
  }
}

@Suite("When a project with sub-projects is moved to another context")
struct NestedContextMoveReplayTests {
  static let log = [
    contextCreated("v1", "Work", lamport: 1),
    projectCreated("p1", "Home", lamport: 2),
    projectCreated("p2", "Kitchen", under: "p1", lamport: 3),
    projectCreated("p3", "Tap", under: "p2", lamport: 4),
    captured("t1", "buy a washer", lamport: 5),
    moved("t1", to: "p3", lamport: 6),
  ]

  @Test("the whole subtree goes with it", .scenario("projects", "Moved with its subtree"))
  func movingAProjectMovesItsSubtree() {
    let state = LibraryState.replay(Self.log + [projectMovedToContext("p1", toContext: "v1", lamport: 7)])

    #expect(state.context(.default).projects == [])
    #expect(state.context(.default).openTasks == [])
    #expect(
      state.context(ContextID("v1")).projects == [
        project("p1", "Home", context: "v1", children: [sub("p2")]),
        project("p2", "Kitchen", context: "v1", under: "p1", children: [sub("p3")]),
        project("p3", "Tap", context: "v1", under: "p2", tasks: [item("t1", "buy a washer", in: "p3", context: "v1")]),
      ])
  }

  @Test("a sub-project moved alone is top-level there, and its parent stays without it")
  func movingASubprojectUnnestsIt() {
    let state = LibraryState.replay(Self.log + [projectMovedToContext("p2", toContext: "v1", lamport: 7)])

    #expect(state.context(.default).projects == [project("p1", "Home")])
    #expect(state.context(ContextID("v1")).topLevelProjects.map(\.id) == [TaskID("p2")])
    #expect(state.context(ContextID("v1")).subprojects(of: TaskID("p2")).map(\.id) == [TaskID("p3")])
  }
}

@Suite("Next actions of nested projects")
struct NestedNextActionTests {
  /// Home holds, in this order: the sub-project Kitchen (tasks "replace the tap", "paint the wall"), then
  /// the task "clear the attic".
  static func home(_ home: ProjectKind, kitchen: ProjectKind) -> ContextState {
    LibraryState.replay([
      projectCreated("p1", "Home", kind: home, lamport: 1),
      projectCreated("p2", "Kitchen", kind: kitchen, under: "p1", lamport: 2),
      captured("t1", "replace the tap", lamport: 3),
      captured("t2", "paint the wall", lamport: 4),
      captured("t3", "clear the attic", lamport: 5),
      moved("t1", to: "p2", lamport: 6),
      moved("t2", to: "p2", lamport: 7),
      moved("t3", to: "p1", lamport: 8),
    ]).context(.default)
  }

  struct Case: Sendable {
    let home: ProjectKind
    let kitchen: ProjectKind
    let expected: [String]
  }

  @Test(
    "the project hands out its sub-project's next actions as its own child's",
    .scenario("projects", "Next actions of the tree"),
    arguments: [
      Case(home: .parallel, kitchen: .parallel, expected: ["t1", "t2", "t3"]),
      Case(home: .parallel, kitchen: .sequential, expected: ["t1", "t3"]),
      Case(home: .sequential, kitchen: .parallel, expected: ["t1", "t2"]),
      Case(home: .sequential, kitchen: .sequential, expected: ["t1"]),
    ])
  func nextActionsAreRecursive(case kinds: Case) {
    let context = Self.home(kinds.home, kitchen: kinds.kitchen)

    #expect(context.nextActions(of: TaskID("p1")).map(\.id.rawValue) == kinds.expected)
    #expect(context.nextActions.map(\.id.rawValue) == kinds.expected)
  }

  @Test("a sub-project's task is a next action only if every ancestor lets it be")
  func ancestorsGateTheirSubprojects() {
    let context = LibraryState.replay([
      projectCreated("p1", "Home", kind: .sequential, lamport: 1),
      captured("t1", "clear the attic", lamport: 2),
      moved("t1", to: "p1", lamport: 3),
      projectCreated("p2", "Kitchen", under: "p1", lamport: 4),
      captured("t2", "replace the tap", lamport: 5),
      moved("t2", to: "p2", lamport: 6),
    ]).context(.default)

    #expect(context.nextActions(of: TaskID("p2")).map(\.id.rawValue) == ["t2"])
    #expect(context.nextActions.map(\.id.rawValue) == ["t1"])
  }

  @Test(
    "an empty sub-project first in a sequential project holds back the rest",
    .scenario("projects", "An empty sub-project holds back a sequential parent"))
  func emptySubprojectBlocksASequentialParent() {
    let context = LibraryState.replay([
      projectCreated("p1", "Home", kind: .sequential, lamport: 1),
      projectCreated("p2", "Kitchen", under: "p1", lamport: 2),
      captured("t1", "clear the attic", lamport: 3),
      moved("t1", to: "p1", lamport: 4),
    ]).context(.default)

    #expect(context.nextActions(of: TaskID("p1")) == [])
  }

  @Test("a project of another context has none here")
  func projectOfAnotherContextHasNoNextActions() {
    let context = LibraryState.replay([
      contextCreated("v1", "Work", lamport: 1),
      projectCreated("p1", "Q4 plan", context: "v1", lamport: 2),
      captured("t1", "write the report", context: "v1", lamport: 3),
      moved("t1", to: "p1", lamport: 4),
    ]).context(.default)

    #expect(context.nextActions(of: TaskID("p1")) == [])
    #expect(context.nextActions == [])
  }
}
