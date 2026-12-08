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
@Suite("When the projects place shows the top level")
struct LooseTasksInProjectsTests {
  @Test("the tasks filed in no project are listed before the projects, whether clarified or not")
  func looseTasksAreListed() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    #expect(library.columns.first?.entries.map(\.id) == ["task-t2", "task-t3", "project-p1"])
  }

  @Test("a task filed in a project is not listed at the top level")
  func filedTaskIsNotListed() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    #expect(library.columns.first?.entries.map(\.id).contains("task-t1") == false)
  }

  @Test("a clarified loose task can be picked, and shows its card")
  func clarifiedLooseTaskCanBePicked() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    library.selection = TaskID("t3")

    #expect(library.selectedTask?.id == TaskID("t3"))
    #expect(library.cardTarget == .task(TaskID("t3")))
  }

  @Test("completed loose tasks follow when completed items are shown")
  func completedLooseTasksAreListed() {
    let (library, _) = makeInbox(log + [completed("t2", lamport: 7)])
    library.show(.projects)
    #expect(library.columns.first?.entries.map(\.id) == ["task-t3", "project-p1"])

    library.showCompleted = true

    #expect(library.columns.first?.entries.map(\.id).contains("task-t2") == true)
  }

  @Test("a task shown in the projects from another place is picked at the top level when it is in no project")
  func looseTaskIsShownAtTheTopLevel() {
    let (library, _) = makeInbox(log)
    library.show(.priorities)

    library.showInProjects(TaskID("t3"))

    #expect(library.section == .projects)
    #expect(library.path.isEmpty)
    #expect(library.selectedTask?.id == TaskID("t3"))
  }

  @Test("the inbox still lists only the tasks not yet clarified")
  func inboxListsOnlyUnclarifiedTasks() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)

    #expect(library.tasks.map(\.title) == ["buy milk"])
  }

  @Test("picking a loose task closes the project columns to its right")
  func pickingALooseTaskClosesTheProjectColumns() {
    let (library, _) = makeInbox(log)
    library.open(.project(TaskID("p1")))

    library.pickTask(TaskID("t3"), inColumnOf: nil)

    #expect(library.path.isEmpty)
    #expect(library.selectedTask?.id == TaskID("t3"))
  }

  @Test("dropping a task on the first column takes it out of its project")
  func droppingATaskOnTheFirstColumnTakesItOutOfItsProject() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    library.drop(["t1"], on: nil)

    #expect(library.columns.first?.entries.map(\.id).contains("task-t1") == true)
  }
}

@MainActor
@Suite("When a task is moved to another context and the move is undone")
struct MovedTaskInProjectsTests {
  @Test("a clarified task lands at the top level of the other context's projects, and undo takes it back")
  func movedTaskLandsAtTheTopLevel() {
    let (library, _) = makeInbox(log)

    library.move(TaskID("t3"), toContext: ContextID("work"))
    library.showContext(ContextID("work"))
    library.show(.projects)
    #expect(library.columns.first?.entries.map(\.id) == ["task-t3"])

    library.undo()
    #expect(library.columns.first?.entries.isEmpty == true)
    library.showContext(.default)
    library.show(.projects)
    #expect(library.columns.first?.entries.map(\.id).contains("task-t3") == true)
  }
}
