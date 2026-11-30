import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on.

@MainActor
@Suite("Given a task that comes up now and then, with no schedule")
struct AdHocPoolFlowTests {
  @Test("it waits in Today's ad hoc pool, apart from the candidates and the leftovers")
  func itWaitsInTheAdHocPool() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("tidy desk !c")
    library.capture("write a blog post !b 90m")
    library.show(.today)
    library.setAdHoc(try library.task("write a blog post"), to: true)

    #expect(library.plan.adHoc.map(\.task.title) == ["write a blog post"])
    #expect(library.plan.candidates.map(\.task.title) == ["tidy desk"])
    #expect(library.carryOver.isEmpty)
  }

  @Test("pulling it into the day plans it, and once done a new one is back in the pool, which a relaunch keeps")
  func pullingItInAndDoingItBringsItBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let first = try library.task("write a blog post")
    library.setAdHoc(first, to: true)

    library.addToPlan(first)
    #expect(library.plan.entries.map(\.task.title) == ["write a blog post"])
    #expect(library.plan.adHoc.map(\.task.id) == [first])

    library.complete(first)

    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    let next = try relaunched.task("write a blog post")
    #expect(next != first)
    #expect(relaunched.isAdHoc(next))
    #expect(relaunched.plan.adHoc.map(\.task.id) == [next])
    #expect(relaunched.plan.entries.isEmpty)
    #expect(relaunched.plan.adHoc.first?.task.estimate == 90)
  }

  @Test("one planned for the day stays in the pool, below the ones not planned yet")
  func onePlannedStaysInThePoolBelow() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b")
    library.capture("answer email !b")
    library.show(.today)
    library.setAdHoc(try library.task("write a blog post"), to: true)
    library.setAdHoc(try library.task("answer email"), to: true)

    library.addToPlan(try library.task("answer email"))

    #expect(library.plan.adHoc.map(\.task.title) == ["write a blog post", "answer email"])
  }

  @Test("making it ordinary again takes it out of the pool")
  func makingItOrdinaryTakesItOut() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b")
    library.show(.today)
    let task = try library.task("write a blog post")
    library.setAdHoc(task, to: true)
    library.setAdHoc(task, to: false)

    #expect(library.plan.adHoc.isEmpty)
    #expect(library.plan.candidates.map(\.task.title) == ["write a blog post"])
  }
}
