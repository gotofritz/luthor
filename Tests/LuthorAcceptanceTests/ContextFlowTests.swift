import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given a Work context next to the default context")
struct ContextIsolationFlowTests {
  @Test(
    "tasks and projects of one context never show in the other, after a relaunch too",
    .scenario("contexts", "Contexts apart through a relaunch"))
  func nothingLeaksBetweenContexts() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createContext("Work")
    library.capture("write the report")
    _ = try library.createProject("Q4 plan", kind: .parallel)

    library.showContext(.default)
    library.capture("buy milk")
    _ = try library.createProject("Holiday", kind: .parallel)

    #expect(library.tasks.map(\.title) == ["buy milk"])
    #expect(library.projects.map(\.title) == ["Holiday"])
    let atWork = launchApp(on: dir.file("events.jsonl"), context: work)
    #expect(atWork.contexts.map(\.name) == ["Default", "Work"])
    #expect(atWork.tasks.map(\.title) == ["write the report"])
    #expect(atWork.projects.map(\.title) == ["Q4 plan"])
  }
}

@MainActor
@Suite("Given a log written before contexts existed")
struct PreContextLogFlowTests {
  @Test("its tasks and projects show in the default context", .scenario("contexts", "An old log"))
  func oldLogReplaysIntoTheDefaultContext() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let lines = [
      #"{"data":{"taskID":"t1","title":"buy milk"},"device":"mac","id":"e1","lamport":1,"type":"TaskCaptured"}"#,
      #"{"data":{"kind":"parallel","taskID":"p1","title":"Holiday"},"device":"mac","id":"e2","lamport":2,"type":"TaskCaptured"}"#,
    ]
    try (lines.joined(separator: "\n") + "\n").write(to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)

    let library = launchApp(on: dir.file("events.jsonl"))

    #expect(library.contexts.map(\.name) == ["Default"])
    #expect(library.tasks.map(\.title) == ["buy milk"])
    #expect(library.projects.map(\.title) == ["Holiday"])
  }
}

@MainActor
@Suite("Given a task in the default context and a project in Work")
struct CrossContextMoveFlowTests {
  @Test(
    "filing the task into the project is refused, and moving it to Work takes it across",
    .scenario("contexts", "Only a move crosses over"))
  func onlyAMoveToTheContextCrossesOver() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write the report")
    let task = try library.task("write the report")
    let work = try library.createContext("Work")
    let plan = try library.createProject("Q4 plan", kind: .parallel)
    library.showContext(.default)

    library.file(task, into: plan)
    #expect(library.tasks.map(\.title) == ["write the report"])

    library.move(task, toContext: work)
    #expect(library.tasks.isEmpty)
    library.showContext(work)
    #expect(library.tasks.map(\.title) == ["write the report"])
    library.file(task, into: plan)
    library.open(.project(plan))
    #expect(library.tasks.map(\.title) == ["write the report"])
  }
}

@MainActor
@Suite("Given a Work context with a task and a project, next to the default context")
struct ContextDeletionFlowTests {
  @Test(
    "deleting Work takes all of it away and keeps the default context, after a relaunch too",
    .scenario("contexts", "Deleted through a relaunch"))
  func deletingAContextTakesEverythingInItAway() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("buy milk")
    let work = try library.createContext("Work")
    library.capture("write the report")
    _ = try library.createProject("Q4 plan", kind: .parallel)

    library.deleteContext(work)

    #expect(library.currentContext == .default)
    #expect(library.contexts.map(\.name) == ["Default"])
    #expect(library.tasks.map(\.title) == ["buy milk"])
    let relaunched = launchApp(on: dir.file("events.jsonl"), context: work)
    #expect(relaunched.contexts.map(\.name) == ["Default"])
    #expect(relaunched.currentContext == .default)
    #expect(relaunched.tasks.map(\.title) == ["buy milk"])
    #expect(relaunched.projects.isEmpty)
  }
}
