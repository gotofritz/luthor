import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let log = [
  projectCreated("p1", "Garden", lamport: 1),
  captured("t1", "buy milk", lamport: 2),
  captured("t2", "call bank", lamport: 3),
  captured("t3", "mow the lawn", under: "p1", lamport: 4),
  prioritized("t2", as: .critical, lamport: 5),
]

@MainActor
@Suite("When the inbox holds the tasks filed in no project")
struct InboxContainerTests {
  @Test("a clarified task is listed too")
  func clarifiedTaskIsListed() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)

    #expect(library.tasks.map(\.title) == ["buy milk", "call bank"])
  }

  @Test("the projects view lists the projects only, with no task of the inbox")
  func projectsListNoLooseTask() {
    let (library, _) = makeInbox(log)
    library.show(.projects)

    #expect(library.columns.first?.entries.map(\.id) == ["project-p1"])
  }

  @Test("giving the task being edited a priority leaves it in the list")
  func priorityKeepsTheTask() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t1")

    library.prioritize(TaskID("t1"), as: .important)

    #expect(library.tasks.map(\.title) == ["buy milk", "call bank"])
    #expect(library.selectedTask?.id == TaskID("t1"))
  }

  @Test("filing the task being edited keeps it listed and selected, so its card stays open")
  func filingKeepsTheTaskListedWhileSelected() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t1")

    library.file(TaskID("t1"), into: TaskID("p1"))

    #expect(library.tasks.map(\.title) == ["buy milk", "call bank"])
    #expect(library.selectedTask?.id == TaskID("t1"))
  }

  @Test("the filed task leaves the list once another task is picked")
  func filedTaskLeavesWhenAnotherIsPicked() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t1")
    library.file(TaskID("t1"), into: TaskID("p1"))

    library.selection = TaskID("t2")

    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("the filed task leaves the list once the selection is cleared")
  func filedTaskLeavesWhenDeselected() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t1")
    library.file(TaskID("t1"), into: TaskID("p1"))

    library.selection = nil

    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("the filed task leaves the inbox when another view is shown and the inbox shown again")
  func filedTaskLeavesWhenTheViewChanges() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t1")
    library.file(TaskID("t1"), into: TaskID("p1"))

    library.show(.priorities)
    library.show(.inbox)

    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("a task filed from a project's column is not kept in the inbox")
  func taskFiledElsewhereIsNotKept() {
    let (library, _) = makeInbox(log)
    library.show(.inbox)
    library.selection = TaskID("t2")

    library.file(TaskID("t1"), into: TaskID("p1"))

    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("a task shown in the projects from another view is picked in the inbox when it is in no project")
  func looseTaskIsRevealedInTheInbox() {
    let (library, _) = makeInbox(log)
    library.show(.priorities)

    library.showInProjects(TaskID("t2"))

    #expect(library.section == .inbox)
    #expect(library.selectedTask?.id == TaskID("t2"))
  }
}
