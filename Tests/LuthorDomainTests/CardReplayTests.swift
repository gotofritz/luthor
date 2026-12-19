import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a task is renamed")
struct TaskRenameReplayTests {
  @Test("the open task has the new title")
  func renamedTaskHasTheNewTitle() {
    let log = [captured("t1", "buy mlik", lamport: 1), renamed("t1", to: "buy milk", lamport: 2)]

    #expect(LibraryState.replay(log).context(.default).openTasks == [item("t1", "buy milk")])
  }

  @Test("so does the copy in its project", .scenario("cards", "Shown in its project"))
  func renamedTaskIsRenamedInItsProject() {
    let log = [
      projectCreated("p1", "Holiday", lamport: 1), captured("t1", "book flights", lamport: 2),
      moved("t1", to: "p1", lamport: 3), renamed("t1", to: "book trains", lamport: 4),
    ]

    #expect(
      LibraryState.replay(log).context(.default).projects == [
        project("p1", "Holiday", tasks: [item("t1", "book trains", in: "p1")])
      ])
  }

  @Test("a completed task takes the new title")
  func completedTaskIsRenamed() {
    let log = [captured("t1", "buy milk", lamport: 1), completed("t1", lamport: 2), renamed("t1", to: "x", lamport: 3)]

    #expect(LibraryState.replay(log).context(.default).completedTasks.map(\.item.title) == ["x"])
  }
}

@Suite("When a task is given notes")
struct TaskNotesReplayTests {
  @Test("the task carries them")
  func notedTaskCarriesTheNotes() {
    let log = [captured("t1", "buy milk", lamport: 1), noted("t1", "oat, not soy", lamport: 2)]

    #expect(LibraryState.replay(log).context(.default).openTasks == [item("t1", "buy milk", notes: "oat, not soy")])
  }

  @Test("clearing them leaves none")
  func clearedNotesAreGone() {
    let log = [captured("t1", "buy milk", lamport: 1), noted("t1", "oat", lamport: 2), noted("t1", nil, lamport: 3)]

    #expect(LibraryState.replay(log).context(.default).openTasks == [item("t1", "buy milk")])
  }

  @Test(
    "they follow the task into a project, a completion and a reopening", .scenario("cards", "Notes follow the item"))
  func notesSurviveMovesAndCompletion() {
    let log = [
      captured("t1", "buy milk", lamport: 1), noted("t1", "oat", lamport: 2), projectCreated("p1", "Shop", lamport: 3),
      moved("t1", to: "p1", lamport: 4), prioritized("t1", as: .critical, lamport: 5), completed("t1", lamport: 6),
    ]
    let completedContext = LibraryState.replay(log).context(.default)
    let reopenedContext = LibraryState.replay(log + [reopened("t1", lamport: 7)]).context(.default)

    #expect(completedContext.completedTasks.map(\.item.notes) == ["oat"])
    #expect(reopenedContext.openTasks.map(\.notes) == ["oat"])
  }

  @Test("the task keeps them when it is filed, prioritized or sent to another context")
  func notesSurviveEdits() {
    let log = [
      contextCreated("v2", "Work", lamport: 1), captured("t1", "report", lamport: 2), noted("t1", "q3", lamport: 3),
      estimated("t1", as: 30, lamport: 4), movedToContext("t1", toContext: "v2", lamport: 5),
    ]

    #expect(
      LibraryState.replay(log).context(ContextID("v2")).openTasks
        == [item("t1", "report", context: "v2", estimate: 30, notes: "q3")])
  }

  @Test("notes on a completed task still apply")
  func notesOnACompletedTaskApply() {
    let log = [captured("t1", "buy milk", lamport: 1), completed("t1", lamport: 2), noted("t1", "late", lamport: 3)]

    #expect(LibraryState.replay(log).context(.default).completedTasks.map(\.item.notes) == ["late"])
  }
}

@Suite("When a project is edited")
struct ProjectCardReplayTests {
  static let log = [
    projectCreated("p1", "Holiday", kind: .parallel, lamport: 1), captured("t1", "book flights", lamport: 2),
    captured("t2", "pack", lamport: 3), moved("t1", to: "p1", lamport: 4), moved("t2", to: "p1", lamport: 5),
  ]

  @Test("renaming it gives it the new title and keeps its tasks")
  func renamedProjectKeepsItsTasks() {
    let state = LibraryState.replay(Self.log + [projectRenamed("p1", to: "Summer", lamport: 6)])

    #expect(
      state.context(.default).projects == [
        project(
          "p1", "Summer", tasks: [item("t1", "book flights", in: "p1"), item("t2", "pack", in: "p1")])
      ])
  }

  @Test("it can be made sequential, which holds back all but its first task", .scenario("cards", "Made sequential"))
  func sequentialProjectHoldsBackLaterTasks() {
    let context = LibraryState.replay(Self.log + [kindChanged("p1", to: .sequential, lamport: 6)]).context(.default)

    #expect(context.projects.first?.kind == .sequential)
    #expect(context.nextActions.map(\.title) == ["book flights"])
  }

  @Test("and back to parallel", .scenario("cards", "Back to parallel"))
  func backToParallel() {
    let log = Self.log + [kindChanged("p1", to: .sequential, lamport: 6), kindChanged("p1", to: .parallel, lamport: 7)]
    let context = LibraryState.replay(log).context(.default)

    #expect(context.nextActions.map(\.title) == ["book flights", "pack"])
  }

  @Test("notes are set and cleared")
  func projectNotes() {
    let withNotes = LibraryState.replay(Self.log + [projectNoted("p1", "https://example.com", lamport: 6)])
    let cleared = LibraryState.replay(
      Self.log + [projectNoted("p1", "x", lamport: 6), projectNoted("p1", nil, lamport: 7)])

    #expect(withNotes.context(.default).projects.first?.notes == "https://example.com")
    #expect(cleared.context(.default).projects.first?.notes == nil)
  }

  @Test("a completed project takes a rename and notes, but keeps its kind")
  func completedProjectTakesContentEdits() {
    let log =
      Self.log + [
        projectCompleted("p1", lamport: 6), projectRenamed("p1", to: "x", lamport: 7),
        kindChanged("p1", to: .sequential, lamport: 8), projectNoted("p1", "late", lamport: 9),
      ]
    let completedProject = LibraryState.replay(log).context(.default).completedProjects.first?.item

    #expect(completedProject?.title == "x")
    #expect(completedProject?.kind == .parallel)
    #expect(completedProject?.notes == "late")
  }

  @Test("the edits keep a project's place among its parent's children")
  func editsKeepTheTree() {
    let log = [
      projectCreated("p1", "Home", lamport: 1), projectCreated("p2", "Kitchen", under: "p1", lamport: 2),
      projectRenamed("p2", to: "Cooking", lamport: 3), kindChanged("p2", to: .sequential, lamport: 4),
    ]

    #expect(
      LibraryState.replay(log).context(.default).projects == [
        project("p1", "Home", children: [sub("p2")]),
        project("p2", "Cooking", kind: .sequential, under: "p1"),
      ])
  }
}
