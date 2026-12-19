import LuthorDomain
import LuthorTestSupport
import Testing

private func commands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When a context is created or renamed")
struct ContextCommandTests {
  @Test("creating one writes ContextCreated with the trimmed name", .scenario("contexts", "Created"))
  func createContextWritesContextCreated() throws {
    let events = try commands().createContext(name: " Work ", log: [])

    #expect(events == [contextCreated("id-2", "Work", id: "id-1", lamport: 1)])
  }

  @Test("a blank name is refused", .scenario("contexts", "A blank name"), arguments: ["", "  "])
  func blankContextNameIsRefused(name: String) {
    #expect(throws: CommandError.blankTitle) { try commands().createContext(name: name, log: []) }
  }

  @Test("a name another context has, in any case, is refused", .scenario("contexts", "A name already taken"))
  func duplicateContextNameIsRefused() {
    #expect(throws: CommandError.duplicateContextName("default")) {
      try commands().createContext(name: "default", log: [])
    }
  }

  @Test("renaming one writes ContextRenamed", .scenario("contexts", "Renamed"))
  func renameContextWritesContextRenamed() throws {
    let events = try commands().renameContext(.default, to: "Private", log: [captured("t1", "a", lamport: 4)])

    #expect(events == [contextRenamed("default", to: "Private", id: "id-1", lamport: 5)])
  }

  @Test(
    "renaming a context to its own name in another case is allowed", .scenario("contexts", "Renamed to its own name"))
  func renamingToTheSameNameIsAllowed() throws {
    #expect(try commands().renameContext(.default, to: "DEFAULT", log: []).count == 1)
  }

  @Test(
    "renaming an unknown context, or to another context's name, is refused", .scenario("contexts", "Invalid renames"))
  func invalidRenamesAreRefused() {
    let log = [contextCreated("v1", "Work", lamport: 1)]

    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands().renameContext(ContextID("v9"), to: "X", log: log)
    }
    #expect(throws: CommandError.duplicateContextName("work")) {
      try commands().renameContext(.default, to: "work", log: log)
    }
    #expect(throws: CommandError.blankTitle) { try commands().renameContext(.default, to: " ", log: log) }
  }
}

@Suite("When a task is captured or a project created in a context")
struct ContextCaptureCommandTests {
  static let log = [
    contextCreated("work", "Work", lamport: 1), projectCreated("wp", "Q4 plan", context: "work", lamport: 2),
  ]

  @Test("the task is captured into that context", .scenario("contexts", "Capture into a context"))
  func captureWritesTheContext() throws {
    let events = try commands().capture(title: "write the report", in: ContextID("work"), log: Self.log)

    #expect(events == [captured("id-2", "write the report", id: "id-1", context: "work", lamport: 3)])
  }

  @Test("a task captured into a project takes the project's context", .scenario("contexts", "Captured into a project"))
  func captureIntoAProjectTakesItsContext() throws {
    let events = try commands().capture(title: "draft", into: TaskID("wp"), log: Self.log)

    #expect(events.first == captured("id-2", "draft", id: "id-1", context: "work", under: "wp", lamport: 3))
  }

  @Test("the project is created in that context", .scenario("contexts", "Capture into a context"))
  func createProjectWritesTheContext() throws {
    let events = try commands().createProject(title: "Offsite", kind: .parallel, in: ContextID("work"), log: Self.log)

    #expect(events == [projectCreated("id-2", "Offsite", id: "id-1", context: "work", lamport: 3)])
  }

  @Test("an unknown context is refused", .scenario("contexts", "Capture into a context"))
  func unknownContextIsRefused() {
    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands().capture(title: "a", in: ContextID("v9"), log: Self.log)
    }
    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands().createProject(title: "a", kind: .parallel, in: ContextID("v9"), log: Self.log)
    }
  }
}

@Suite("Given a task in the default context and a project in Work")
struct CrossContextCommandTests {
  static let log = [
    contextCreated("work", "Work", lamport: 1),
    projectCreated("wp", "Q4 plan", context: "work", lamport: 2),
    captured("t1", "write the report", lamport: 3),
    captured("w1", "plan the offsite", context: "work", lamport: 4),
  ]

  @Test("filing the task into the project is refused", .scenario("contexts", "Filing across contexts"))
  func filingAcrossContextsIsRefused() {
    #expect(throws: CommandError.otherContext(TaskID("t1"), TaskID("wp"))) {
      try commands().move(taskID: TaskID("t1"), to: TaskID("wp"), log: Self.log)
    }
  }

  @Test("moving the task to Work writes TaskMovedToContext", .scenario("contexts", "A task moved"))
  func moveTaskToContextWritesTaskMovedToContext() throws {
    let events = try commands().move(taskID: TaskID("t1"), toContext: ContextID("work"), log: Self.log)

    #expect(events == [movedToContext("t1", toContext: "work", id: "id-1", lamport: 5)])
  }

  @Test("moving the project to the default context writes TaskMovedToContext", .scenario("contexts", "A project moved"))
  func moveProjectToContextWritesProjectMovedToContext() throws {
    let events = try commands().move(projectID: TaskID("wp"), toContext: .default, log: Self.log)

    #expect(events == [projectMovedToContext("wp", toContext: "default", id: "id-1", lamport: 5)])
  }

  @Test("moving either into the context it is in writes nothing", .scenario("contexts", "Moved where it is"))
  func movingWithinAContextWritesNothing() throws {
    #expect(try commands().move(taskID: TaskID("t1"), toContext: .default, log: Self.log).isEmpty)
    #expect(try commands().move(projectID: TaskID("wp"), toContext: ContextID("work"), log: Self.log).isEmpty)
  }

  @Test("moving to an unknown context, or something not open, is refused", .scenario("contexts", "An invalid move"))
  func invalidMovesAreRefused() {
    let commands = commands()

    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands.move(taskID: TaskID("t1"), toContext: ContextID("v9"), log: Self.log)
    }
    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands.move(projectID: TaskID("wp"), toContext: ContextID("v9"), log: Self.log)
    }
    #expect(throws: CommandError.noOpenTask("t9")) {
      try commands.move(taskID: TaskID("t9"), toContext: .default, log: Self.log)
    }
    #expect(throws: CommandError.noActiveProject(TaskID("p9"))) {
      try commands.move(projectID: TaskID("p9"), toContext: .default, log: Self.log)
    }
  }
}
