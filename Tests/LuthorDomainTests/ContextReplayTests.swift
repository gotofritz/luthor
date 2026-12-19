import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When the log is empty")
struct EmptyLogContextTests {
  @Test("replay creates the default context", .scenario("contexts", "The default context"))
  func replayCreatesTheDefaultContext() {
    #expect(LibraryState.replay([]).contexts == [ContextItem(id: .default, name: "Default")])
  }
}

@Suite("When contexts are created and renamed")
struct ContextLifecycleReplayTests {
  @Test("they are listed after the default context, in creation order", .scenario("contexts", "Creation order"))
  func createdContextsFollowTheDefaultContext() {
    let state = LibraryState.replay([
      contextCreated("v2", "Private", lamport: 2), contextCreated("v1", "Work", lamport: 1),
    ])

    #expect(state.contexts.map(\.name) == ["Default", "Work", "Private"])
  }

  @Test("creating one again under the same ID changes nothing", .scenario("contexts", "Created again"))
  func recreatingAContextIsIgnored() {
    let state = LibraryState.replay([
      contextCreated("v1", "Work", id: "e1", lamport: 1),
      contextCreated("v1", "Other", id: "e2", lamport: 2),
    ])

    #expect(state.contexts.map(\.name) == ["Default", "Work"])
  }

  @Test("renaming one keeps its place", .scenario("contexts", "Renaming keeps the place"))
  func renamingKeepsThePlace() {
    let state = LibraryState.replay([
      contextCreated("v1", "Work", lamport: 1),
      contextRenamed("default", to: "Private", lamport: 2),
    ])

    #expect(
      state.contexts == [ContextItem(id: .default, name: "Private"), ContextItem(id: ContextID("v1"), name: "Work")])
  }

  @Test("renaming an unknown context changes nothing", .scenario("contexts", "Renaming an unknown context"))
  func renamingAnUnknownContextIsIgnored() {
    #expect(LibraryState.replay([contextRenamed("v9", to: "Work", lamport: 1)]).contexts.map(\.name) == ["Default"])
  }

  @Test("a context is found by its name, ignoring case", .scenario("contexts", "Found by name"))
  func contextsAreFoundByName() {
    let state = LibraryState.replay([contextCreated("v1", "Work", lamport: 1)])

    #expect(state.context(named: "work") == ContextItem(id: ContextID("v1"), name: "Work"))
    #expect(state.context(named: "Home") == nil)
  }
}

@Suite("When events carry no context")
struct DefaultContextReplayTests {
  @Test("their tasks and projects belong to the default context", .scenario("contexts", "An old log"))
  func eventsWithoutAContextBelongToTheDefaultContext() {
    let state = LibraryState.replay([
      captured("t1", "buy milk", lamport: 1), projectCreated("p1", "Holiday", lamport: 2),
    ])

    #expect(state.context(.default).inbox == [item("t1", "buy milk")])
    #expect(state.context(.default).projects == [project("p1", "Holiday")])
  }
}

/// A Work context next to the default context, each with an inbox task and a project holding a task.
private let twoContexts = [
  contextCreated("work", "Work", lamport: 1),
  captured("w1", "write the report", context: "work", lamport: 2),
  captured("w2", "plan the offsite", context: "work", lamport: 3),
  projectCreated("wp", "Q4 plan", kind: .sequential, context: "work", lamport: 4),
  moved("w2", to: "wp", lamport: 5),
  captured("h1", "buy milk", lamport: 6),
  captured("h2", "book flights", lamport: 7),
  projectCreated("hp", "Holiday", lamport: 8),
  moved("h2", to: "hp", lamport: 9),
]

/// Every list a context exposes, as task or project IDs, so each can be checked for leaks.
enum ContextList: String, CaseIterable, Sendable {
  case inbox, openTasks, projects, projectTasks, nextActions, projectNextActions

  func ids(in context: ContextState) -> Set<String> {
    switch self {
    case .inbox: Set(context.inbox.map(\.id.rawValue))
    case .openTasks: Set(context.openTasks.map(\.id.rawValue))
    case .projects: Set(context.projects.map(\.id.rawValue))
    case .projectTasks: Set(context.projects.flatMap(\.tasks).map(\.id.rawValue))
    case .nextActions: Set(context.nextActions.map(\.id.rawValue))
    case .projectNextActions: Set(context.projects.flatMap { context.nextActions(of: $0.id) }.map(\.id.rawValue))
    }
  }
}

@Suite("Given a Work context and the default context")
struct ContextIsolationReplayTests {
  static let work = Set(["w1", "w2", "wp"])
  static let home = Set(["h1", "h2", "hp"])

  @Test(
    "nothing from Work appears in the default context", .scenario("contexts", "Nothing leaks"),
    arguments: ContextList.allCases)
  func workNeverLeaksIntoTheDefaultContext(list: ContextList) {
    let ids = list.ids(in: LibraryState.replay(twoContexts).context(.default))

    #expect(!ids.isEmpty)
    #expect(ids.isDisjoint(with: Self.work))
  }

  @Test(
    "nothing from the default context appears in Work", .scenario("contexts", "Nothing leaks"),
    arguments: ContextList.allCases)
  func theDefaultContextNeverLeaksIntoWork(list: ContextList) {
    let ids = list.ids(in: LibraryState.replay(twoContexts).context(ContextID("work")))

    #expect(!ids.isEmpty)
    #expect(ids.isDisjoint(with: Self.home))
  }

  @Test("an unknown context is empty", .scenario("contexts", "An unknown context"))
  func anUnknownContextIsEmpty() {
    let context = LibraryState.replay(twoContexts).context(ContextID("v9"))

    #expect(context.openTasks.isEmpty && context.projects.isEmpty)
  }

  @Test(
    "a task filed into a project of the other context stays where it is",
    .scenario("contexts", "Filing across contexts"))
  func filingAcrossContextsIsIgnored() {
    let state = LibraryState.replay(twoContexts + [moved("h1", to: "wp", lamport: 10)])

    #expect(state.context(.default).inbox == [item("h1", "buy milk")])
    #expect(state.context(ContextID("work")).projects.first?.tasks.map(\.title) == ["plan the offsite"])
  }
}

@Suite("When a task is moved to another context")
struct TaskMovedToContextReplayTests {
  @Test(
    "it leaves its project and lands in the other context's inbox", .scenario("contexts", "A task arrives in the inbox")
  )
  func movedTaskLandsInTheOtherInbox() {
    let state = LibraryState.replay(twoContexts + [movedToContext("h2", toContext: "work", lamport: 10)])

    #expect(state.context(.default).projects == [project("hp", "Holiday")])
    #expect(
      state.context(ContextID("work")).inbox == [
        item("w1", "write the report", context: "work"), item("h2", "book flights", context: "work"),
      ])
  }

  @Test("a move to an unknown context changes nothing", .scenario("contexts", "Moved to an unknown context"))
  func movingToAnUnknownContextIsIgnored() {
    let state = LibraryState.replay(twoContexts + [movedToContext("h1", toContext: "v9", lamport: 10)])

    #expect(state.export() == LibraryState.replay(twoContexts).export())
    #expect(state.ignoredEvents == [.contextMissing: 1])
  }
}

@Suite("When a project is moved to another context")
struct ProjectMovedToContextReplayTests {
  @Test("it takes its open tasks with it", .scenario("contexts", "A project takes its tasks"))
  func movedProjectTakesItsTasks() {
    let state = LibraryState.replay(twoContexts + [projectMovedToContext("hp", toContext: "work", lamport: 10)])

    #expect(state.context(.default).projects.isEmpty)
    #expect(state.context(.default).openTasks.map(\.title) == ["buy milk"])
    #expect(
      state.context(ContextID("work")).projects.last
        == project("hp", "Holiday", context: "work", tasks: [item("h2", "book flights", in: "hp", context: "work")]))
  }

  @Test("a move to an unknown context changes nothing", .scenario("contexts", "Moved to an unknown context"))
  func movingToAnUnknownContextIsIgnored() {
    let state = LibraryState.replay(twoContexts + [projectMovedToContext("hp", toContext: "v9", lamport: 10)])

    #expect(state.export() == LibraryState.replay(twoContexts).export())
    #expect(state.ignoredEvents == [.contextMissing: 1])
  }
}
