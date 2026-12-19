import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let gardenLog = [
  projectCreated("p1", "Garden", lamport: 1),
  captured("t1", "mow the lawn", under: "p1", lamport: 2),
  projectCreated("p2", "Roses", under: "p1", lamport: 3),
]

@MainActor
@Suite("When a task is shown in the projects from another view")
struct ShowInProjectsViewModelTests {
  @Test("its project opens with the task picked, so the siblings show", .scenario("navigation", "Show in Projects"))
  func projectOpensWithTheTaskPicked() {
    let (library, _) = makeInbox(gardenLog)
    library.show(.priorities)

    library.showInProjects(TaskID("t1"))

    #expect(library.section == .projects)
    #expect(library.path == [TaskID("p1")])
    #expect(library.selection == TaskID("t1"))
  }

  @Test("a task in no project is picked in the inbox", .scenario("navigation", "A task in no project"))
  func taskInNoProjectIsPickedAtTheTopLevel() {
    let (library, _) = makeInbox([captured("t9", "buy milk", lamport: 1)])
    library.show(.today)

    library.showInProjects(TaskID("t9"))

    #expect(library.section == .inbox)
    #expect(library.path.isEmpty)
    #expect(library.selection == TaskID("t9"))
  }

  @Test("a task that does not exist changes nothing", .scenario("navigation", "An unknown task"))
  func unknownTaskChangesNothing() {
    let (library, _) = makeInbox(gardenLog)
    library.show(.priorities)

    library.showInProjects(TaskID("nope"))

    #expect(library.section == .priorities)
  }
}

@MainActor
@Suite("When a task in a sub-project is shown in the projects")
struct ShowInSubProjectViewModelTests {
  private static let log = [
    projectCreated("p1", "Garden", lamport: 1),
    projectCreated("p2", "Roses", under: "p1", lamport: 2),
    captured("t1", "prune", under: "p2", lamport: 3),
    prioritized("t1", as: .critical, lamport: 4),
  ]

  @Test("the pick survives the next reload", .scenario("navigation", "The pick survives a reload"))
  func pickSurvivesReload() {
    let (library, _) = makeInbox(Self.log)
    library.show(.priorities)

    library.showInProjects(TaskID("t1"))
    library.reload()

    #expect(library.path == [TaskID("p1"), TaskID("p2")])
    #expect(library.selection == TaskID("t1"))
    #expect(library.selectedTask?.id == TaskID("t1"))
  }
}
