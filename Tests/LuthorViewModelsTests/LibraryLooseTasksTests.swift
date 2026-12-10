import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let log = [
  contextCreated("work", "Work", lamport: 1),
  projectCreated("p1", "Garden", lamport: 2),
  captured("t1", "mow the lawn", under: "p1", lamport: 3),
  captured("t2", "buy milk", lamport: 4),
  captured("t3", "call bank", lamport: 5),
  prioritized("t3", as: .critical, lamport: 6),
]

@MainActor
@Suite("When the projects view shows the top level")
struct LooseTasksInProjectsTests {
  @Test("the tasks filed in no project are not listed, only the projects")
  func looseTasksAreNotListed() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    #expect(library.columns.first?.entries.map(\.id) == ["project-p1"])
  }

  @Test("the inbox lists the tasks filed in no project, whether clarified or not")
  func inboxListsLooseTasks() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)

    #expect(library.tasks.map(\.title) == ["buy milk", "call bank"])
  }

  @Test("a clarified loose task can be picked in the inbox, and shows its card")
  func clarifiedLooseTaskCanBePicked() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)

    library.selection = TaskID("t3")

    #expect(library.selectedTask?.id == TaskID("t3"))
    #expect(library.cardTarget == .task(TaskID("t3")))
  }

  @Test("completed loose tasks follow in the inbox when completed items are shown")
  func completedLooseTasksAreListed() {
    let (library, _) = makeInbox(log + [completed("t2", lamport: 7)])
    library.show(.inbox)
    #expect(library.tasks.map(\.id.rawValue) == ["t3"])

    library.showCompleted = true

    #expect(library.tasks.map(\.id.rawValue) == ["t3", "t2"])
  }

  @Test("a task shown in the projects from another view is picked in the inbox when it is in no project")
  func looseTaskIsShownInTheInbox() {
    let (library, _) = makeInbox(log)
    library.show(.priorities)

    library.showInProjects(TaskID("t3"))

    #expect(library.section == .inbox)
    #expect(library.path.isEmpty)
    #expect(library.selectedTask?.id == TaskID("t3"))
  }

  @Test("picking a loose task closes the project columns to its right")
  func pickingALooseTaskClosesTheProjectColumns() {
    let (library, _) = makeInbox(log)
    library.open(.project(TaskID("p1")))

    library.pickTask(TaskID("t3"), inColumnOf: nil)

    #expect(library.path.isEmpty)
    #expect(library.selection == TaskID("t3"))
  }

  @Test("dropping a task on the first column takes it out of its project, into the inbox")
  func droppingATaskOnTheFirstColumnTakesItOutOfItsProject() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    library.drop(["t1"], on: nil)

    library.show(.inbox)
    #expect(library.tasks.map(\.id.rawValue).contains("t1"))
  }
}

@MainActor
@Suite("When a task is moved to another context and the move is undone")
struct MovedTaskInProjectsTests {
  @Test("a clarified task lands in the other context's inbox, and undo takes it back")
  func movedTaskLandsAtTheTopLevel() {
    let (library, _) = makeInbox(log)

    library.move(TaskID("t3"), toContext: ContextID("work"))
    library.showContext(ContextID("work"))
    library.show(.inbox)
    #expect(library.tasks.map(\.id.rawValue) == ["t3"])

    library.undo()
    #expect(library.tasks.isEmpty)
    library.showContext(.default)
    library.show(.inbox)
    #expect(library.tasks.map(\.id.rawValue).contains("t3"))
  }
}
