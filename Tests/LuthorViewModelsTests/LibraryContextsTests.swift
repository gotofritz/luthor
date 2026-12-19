import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

/// A Work context next to the default context, each with an inbox task and a project holding a task.
private let twoContexts = [
  contextCreated("work", "Work", lamport: 1),
  captured("w1", "write the report", context: "work", lamport: 2),
  captured("w2", "plan the offsite", context: "work", lamport: 3),
  projectCreated("wp", "Q4 plan", context: "work", lamport: 4),
  moved("w2", to: "wp", lamport: 5),
  captured("h1", "buy milk", lamport: 6),
  captured("h2", "book flights", lamport: 7),
  projectCreated("hp", "Holiday", kind: .sequential, lamport: 8),
  moved("h2", to: "hp", lamport: 9),
]

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = twoContexts, context: ContextID = .default) -> (
  LibraryViewModel, InMemoryEventLog
) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), context: context,
    today: { date("2026-10-19") })
  library.reload()
  return (library, log)
}

@MainActor
@Suite("When the window opens on a context")
struct ContextLaunchViewModelTests {
  @Test("the context switcher lists every context, the default one first", .scenario("contexts", "Contexts are listed"))
  func contextsAreListed() {
    let (library, _) = makeLibrary()

    #expect(
      library.contexts == [
        ContextItem(id: .default, name: "Default"), ContextItem(id: ContextID("work"), name: "Work"),
      ])
  }

  @Test("the lists show only that context", .scenario("contexts", "Only that context"))
  func listsShowOnlyThatContext() {
    let (library, _) = makeLibrary(context: ContextID("work"))

    #expect(library.currentContext == ContextID("work"))
    #expect(library.tasks.map(\.title) == ["write the report"])
    #expect(library.projects.map(\.title) == ["Q4 plan"])
  }

  @Test(
    "a remembered context that no longer exists falls back to the default context",
    .scenario("contexts", "A context that is gone"))
  func unknownContextFallsBackToTheDefault() {
    let (library, _) = makeLibrary(context: ContextID("gone"))

    #expect(library.currentContext == .default)
    #expect(library.tasks.map(\.title) == ["buy milk"])
  }
}

/// Every list the window shows, as task or project IDs, so each can be checked for leaks.
enum WindowList: String, CaseIterable, Sendable {
  case inbox, today, projects, projectTasks, nextActions

  @MainActor
  func ids(in library: LibraryViewModel) -> Set<String> {
    switch self {
    case .inbox:
      library.open(.inbox)
      return Set(library.tasks.map(\.id.rawValue))
    case .today:
      library.show(.today)
      return Set(library.tasks.map(\.id.rawValue))
    case .projects:
      return Set(library.projects.map(\.id.rawValue))
    case .projectTasks, .nextActions:
      var ids = Set<String>()
      for project in library.projects {
        library.open(.project(project.id))
        ids.formUnion(self == .projectTasks ? library.tasks.map(\.id.rawValue) : library.nextActions.map(\.rawValue))
      }
      return ids
    }
  }
}

@MainActor
@Suite("Given a Work context and the default context in the window")
struct ContextIsolationViewModelTests {
  @Test(
    "nothing from Work is listed in the default context", .scenario("contexts", "Nothing leaks"),
    arguments: WindowList.allCases)
  func workNeverLeaksIntoTheDefaultContext(list: WindowList) {
    let (library, _) = makeLibrary(context: ContextID("work"))
    library.showContext(.default)

    let ids = list.ids(in: library)

    #expect(!ids.isEmpty)
    #expect(ids.isDisjoint(with: ["w1", "w2", "wp"]))
  }

  @Test(
    "nothing from the default context is listed in Work", .scenario("contexts", "Nothing leaks"),
    arguments: WindowList.allCases)
  func theDefaultContextNeverLeaksIntoWork(list: WindowList) {
    let (library, _) = makeLibrary()
    library.showContext(ContextID("work"))

    let ids = list.ids(in: library)

    #expect(!ids.isEmpty)
    #expect(ids.isDisjoint(with: ["h1", "h2", "hp"]))
  }
}

@MainActor
@Suite("When the window switches context")
struct ContextSwitchingViewModelTests {
  @Test("it shows that context's inbox, with nothing selected", .scenario("contexts", "Switching"))
  func switchingShowsTheInboxOfTheContext() {
    let (library, _) = makeLibrary()
    library.open(.project(TaskID("hp")))
    library.selection = TaskID("h2")

    library.showContext(ContextID("work"))

    #expect(library.currentContext == ContextID("work"))
    #expect(library.sidebarSelection == .inbox)
    #expect(library.selection == nil)
    #expect(library.tasks.map(\.title) == ["write the report"])
  }

  @Test("tasks and projects created there belong to it", .scenario("contexts", "Captured into the context shown"))
  func capturesGoIntoTheCurrentContext() {
    let (library, log) = makeLibrary()
    library.showContext(ContextID("work"))
    library.draft = "book a room"
    library.submit()
    library.addProject(titled: "Offsite", kind: .parallel, under: nil)

    #expect(
      log.events.suffix(2) == [
        captured("id-2", "book a room", id: "id-1", context: "work", on: "2026-10-19", lamport: 10),
        projectCreated("id-4", "Offsite", id: "id-3", context: "work", on: "2026-10-19", lamport: 11),
      ])
  }
}

@MainActor
@Suite("When a context is created or renamed from the context switcher")
struct ContextManagementViewModelTests {
  @Test("a new context is listed and shown", .scenario("contexts", "A new context is shown"))
  func createdContextIsShown() {
    let (library, log) = makeLibrary([])

    library.createContext(named: "Work")

    #expect(log.events == [contextCreated("id-2", "Work", id: "id-1", lamport: 1)])
    #expect(library.contexts.map(\.name) == ["Default", "Work"])
    #expect(library.currentContext == ContextID("id-2"))
  }

  @Test(
    "a blank or taken name creates nothing", .scenario("contexts", "An invalid name from the window"),
    arguments: ["  ", "work"])
  func invalidNameCreatesNothing(name: String) {
    let (library, log) = makeLibrary()

    library.createContext(named: name)

    #expect(log.events == twoContexts)
    #expect(library.currentContext == .default)
  }

  @Test("renaming a context lists it under the new name", .scenario("contexts", "A context renamed in the window"))
  func renamedContextIsListed() {
    let (library, _) = makeLibrary()

    library.renameContext(.default, to: "Private")

    #expect(library.contexts.map(\.name) == ["Private", "Work"])
  }
}

@MainActor
@Suite("When a task or project is moved to another context")
struct ContextMoveViewModelTests {
  @Test(
    "the task leaves the list and shows in the other context's inbox",
    .scenario("contexts", "A moved task leaves the list"))
  func movedTaskLeavesTheList() {
    let (library, _) = makeLibrary()

    library.move(TaskID("h1"), toContext: ContextID("work"))

    #expect(library.tasks.isEmpty)
    library.showContext(ContextID("work"))
    #expect(library.tasks.map(\.title) == ["write the report", "buy milk"])
  }

  @Test(
    "moving the selected task selects the one that takes its place", .scenario("contexts", "The next task is selected"))
  func moveSelectedSelectsTheNextTask() {
    let (library, _) = makeLibrary(twoContexts + [captured("h3", "call mum", lamport: 10)])
    library.selection = TaskID("h1")

    library.moveSelected(toContext: ContextID("work"))

    #expect(library.selection == TaskID("h3"))
  }

  @Test(
    "undo brings the moved task back to the list, and redo takes it across again",
    .scenario("contexts", "Undoing a move"))
  func undoBringsTheMovedTaskBack() {
    let (library, _) = makeLibrary()

    library.move(TaskID("h1"), toContext: ContextID("work"))
    library.undo()

    #expect(library.tasks.map(\.title) == ["buy milk"])
    library.redo()
    #expect(library.tasks.isEmpty)
  }

  @Test("undo brings back a task moved from a project, in its project", .scenario("contexts", "Undoing a move"))
  func undoBringsBackATaskMovedFromAProject() {
    let (library, _) = makeLibrary()
    library.open(.project(TaskID("hp")))

    library.move(TaskID("h2"), toContext: ContextID("work"))
    library.undo()

    #expect(library.projects.first { $0.id == TaskID("hp") }?.children.count == 1)
  }

  @Test(
    "undo brings back the selected task that was moved, and a moved project", .scenario("contexts", "Undoing a move"))
  func undoBringsBackASelectedTaskAndAProject() {
    let (library, _) = makeLibrary(twoContexts + [captured("h3", "call mum", lamport: 10)])
    library.selection = TaskID("h1")
    library.moveSelected(toContext: ContextID("work"))
    library.undo()
    #expect(library.tasks.map(\.title).contains("buy milk"))

    library.moveProject(TaskID("hp"), toContext: ContextID("work"))
    library.undo()
    #expect(library.projects.map(\.title) == ["Holiday"])
  }

  @Test(
    "a project moved away leaves the sidebar, and if shown, the inbox is shown",
    .scenario("contexts", "A moved project leaves the sidebar"))
  func movedProjectLeavesTheSidebar() {
    let (library, _) = makeLibrary()
    library.open(.project(TaskID("hp")))

    library.moveProject(TaskID("hp"), toContext: ContextID("work"))

    #expect(library.projects.isEmpty)
    #expect(library.sidebarSelection == .inbox)
    library.showContext(ContextID("work"))
    #expect(library.projects.map(\.title) == ["Q4 plan", "Holiday"])
  }
}

@MainActor
@Suite("When a context is deleted from the context switcher")
struct ContextDeletionViewModelTests {
  @Test(
    "it leaves the list with its tasks, and the window shows the default context",
    .scenario("contexts", "The context shown is deleted"))
  func deletingTheContextShownFallsBackToTheDefaultContext() {
    let (library, log) = makeLibrary(context: ContextID("work"))

    library.deleteContext(ContextID("work"))

    #expect(log.events.last == contextDeleted("work", id: "id-1", lamport: 10))
    #expect(library.contexts.map(\.name) == ["Default"])
    #expect(library.currentContext == .default)
    #expect(library.tasks.map(\.title) == ["buy milk"])
  }

  @Test("deleting another context leaves the window where it is", .scenario("contexts", "Another is deleted"))
  func deletingAnotherContextKeepsTheWindow() {
    let (library, _) = makeLibrary()

    library.deleteContext(ContextID("work"))

    #expect(library.currentContext == .default)
    #expect(library.tasks.map(\.title) == ["buy milk"])
  }

  @Test("the settings view is not left on a context that is gone", .scenario("contexts", "Settings leave it"))
  func settingsViewLeavesTheDeletedContext() {
    let (library, _) = makeLibrary()
    library.editContext(ContextID("work"))

    library.deleteContext(ContextID("work"))

    #expect(library.contextEdited == .default)
  }

  @Test(
    "deleting it from the settings view leaves the window in the settings, on the context now shown",
    .scenario("contexts", "Settings stay open"))
  func settingsStayOpen() {
    let (library, _) = makeLibrary(context: ContextID("work"))
    library.editContext(ContextID("work"))

    library.deleteContext(ContextID("work"))

    #expect(library.section == .settings)
    #expect(library.contextEdited == .default)
  }

  @Test("a project and a task open in it are not left selected", .scenario("contexts", "Selection cleared"))
  func selectionIsClearedWithTheContext() {
    let (library, _) = makeLibrary(context: ContextID("work"))
    library.open(.project(TaskID("wp")))
    library.selection = TaskID("w2")

    library.deleteContext(ContextID("work"))

    #expect(library.sidebarSelection == .inbox)
    #expect(library.selection == nil)
  }

  @Test("the only context cannot be deleted", .scenario("contexts", "The last context in the window"))
  func theLastContextStays() {
    let (library, log) = makeLibrary([])

    library.deleteContext(.default)

    #expect(log.events.isEmpty)
    #expect(library.contexts.map(\.name) == ["Default"])
  }

  @Test("there is nothing to undo that reached into it", .scenario("contexts", "Undo is cleared"))
  func undoIsClearedByTheDeletion() {
    let (library, _) = makeLibrary(context: ContextID("work"))
    library.draft = "book a room"
    library.submit()
    #expect(library.canUndo)

    library.deleteContext(ContextID("work"))

    #expect(!library.canUndo)
  }
}

@MainActor
@Suite("When a context is added from the settings view")
struct ContextAddedInSettingsViewModelTests {
  @Test(
    "it is listed and picked for editing, and the window stays in the settings on the context it was in",
    .scenario("contexts", "Added in the settings"))
  func addedContextIsPickedForEditing() {
    let (library, log) = makeLibrary()
    library.show(.settings)

    library.addContextInSettings(named: "Garden")

    #expect(log.events.last == contextCreated("id-2", "Garden", id: "id-1", lamport: 10))
    #expect(library.contexts.map(\.name) == ["Default", "Work", "Garden"])
    #expect(library.section == .settings)
    #expect(library.currentContext == .default)
    #expect(library.contextEdited == ContextID("id-2"))
  }

  @Test(
    "a blank or taken name adds nothing and keeps the context picked",
    .scenario("contexts", "An invalid name in the settings"), arguments: ["  ", "work"])
  func invalidNameAddsNothing(name: String) {
    let (library, log) = makeLibrary()
    library.editContext(ContextID("work"))

    library.addContextInSettings(named: name)

    #expect(log.events == twoContexts)
    #expect(library.contextEdited == ContextID("work"))
  }
}
