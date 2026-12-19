import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on.

@MainActor
@Suite("Given tasks, when I tag them on their cards")
struct TagCardFlowTests {
  @Test(
    "the Tags view lists the tag and its tasks, and a relaunch still has them", .scenario("tags", "A tag is picked"))
  func theTagsViewListsTheTagAndItsTasks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("call bank")
    library.capture("call mum")
    library.capture("write report")
    let bank = try library.task("call bank")
    let mum = try library.task("call mum")
    for task in [bank, mum] {
      library.selection = task
      library.editCard(.task(task))
      let title = try #require(library.selectedTask).title
      library.saveCard(
        ofTask: task, TaskCardDraft(title: title, priority: nil, estimate: nil, due: nil, notes: "", tags: ["calls"]))
    }

    let relaunched = launchApp(on: url)
    relaunched.show(.tags)
    #expect(relaunched.tags.map(\.name) == ["calls"])
    #expect(relaunched.tasks.isEmpty)

    relaunched.showTag(try #require(relaunched.tags.first).id)
    #expect(relaunched.tasks.map(\.title) == ["call bank", "call mum"])
  }

  @Test("taking a tag off a card takes the task off the tag's list", .scenario("tags", "Taken off a card"))
  func takingATagOffACardTakesTheTaskOffTheList() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    let bank = try library.task("call bank")
    library.tagTask(bank, named: "calls")
    library.show(.tags)
    library.showTag(try #require(library.tags.first).id)
    #expect(library.tasks.map(\.title) == ["call bank"])

    library.selection = bank
    library.editCard(.task(bank))
    library.saveCard(ofTask: bank, TaskCardDraft(title: "call bank", priority: nil, estimate: nil, due: nil, notes: ""))

    #expect(library.tasks.isEmpty)
    #expect(library.tags.map(\.name) == ["calls"])
    #expect(library.tagTaskCounts.values.allSatisfy { $0 == 0 })
  }
}

@MainActor
@Suite("Given two contexts, when each has a tag of the same name")
struct TagContextFlowTests {
  @Test("they are different tags, each listing only its own context's tasks")
  func theyAreDifferentTags() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("call bank")
    library.tagTask(try library.task("call bank"), named: "calls")
    let home = ContextID.default
    let work = try library.createContext("Work")
    library.capture("call client")
    library.tagTask(try library.task("call client"), named: "calls")

    library.show(.tags)
    library.showTag(try #require(library.tags.first).id)
    #expect(library.tasks.map(\.title) == ["call client"])

    library.showContext(home)
    library.show(.tags)
    library.showTag(try #require(library.tags.first).id)
    #expect(library.tasks.map(\.title) == ["call bank"])
    #expect(library.tags.count == 1)

    let relaunched = launchApp(on: url, context: work)
    relaunched.show(.tags)
    #expect(relaunched.tags.map(\.name) == ["calls"])
  }

  @Test("taking a task to the other context leaves its tag behind")
  func takingATaskToTheOtherContextLeavesItsTagBehind() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    let bank = try library.task("call bank")
    library.tagTask(bank, named: "calls")
    let work = try library.createContext("Work")
    library.showContext(.default)

    library.move(bank, toContext: work)
    library.show(.tags)
    library.showTag(try #require(library.tags.first).id)

    #expect(library.tasks.isEmpty)
    library.showContext(work)
    #expect(try library.task("call bank") == bank)
    #expect(library.tagItems(of: bank).isEmpty)
  }
}

@MainActor
@Suite("Given Today's candidates, when I filter them by tag")
struct CandidateFilterFlowTests {
  @Test("only the candidates with the tag stay, and the filter is gone after a relaunch")
  func onlyTheCandidatesWithTheTagStay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("call bank")
    library.capture("write report")
    let bank = try library.task("call bank")
    let report = try library.task("write report")
    library.prioritize(bank, as: .critical)
    library.prioritize(report, as: .important)
    library.tagTask(bank, named: "calls")
    library.show(.today)
    #expect(library.plan.candidates.map(\.task.title) == ["call bank", "write report"])
    let calls = try #require(library.tags.first).id

    library.filter = TaskFilter(tags: [calls])

    #expect(library.plan.candidates.map(\.task.title) == ["call bank"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    #expect(relaunched.plan.candidates.map(\.task.title) == ["call bank", "write report"])
  }

  @Test("a priority or a project narrows them too")
  func aPriorityOrAProjectNarrowsThemToo() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let taxes = try library.createProject("taxes", kind: .parallel)
    library.capture("call bank")
    library.capture("write report")
    let bank = try library.task("call bank")
    let report = try library.task("write report")
    library.prioritize(bank, as: .critical)
    library.prioritize(report, as: .important)
    library.file(report, into: taxes)
    library.show(.today)

    library.filter = TaskFilter(priorities: [.critical])
    #expect(library.plan.candidates.map(\.task.title) == ["call bank"])

    library.filter = TaskFilter(projectID: taxes)
    #expect(library.plan.candidates.map(\.task.title) == ["write report"])
  }
}

@MainActor
@Suite("Given a tag on two tasks, when I remove it in the Tags view")
struct RemoveTagFlowTests {
  @Test("it is gone from the view and from the tasks, after a relaunch too", .scenario("tags", "Gone after a relaunch"))
  func theTagIsGoneAfterARelaunch() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("call bank")
    library.capture("call mum")
    let bank = try library.task("call bank")
    library.tagTask(bank, named: "calls")
    library.tagTask(try library.task("call mum"), named: "calls")
    library.show(.tags)
    let calls = try #require(library.tags.first).id
    #expect(library.tagUseCount(calls) == 2)

    library.removeTag(calls)

    #expect(library.tags.isEmpty)
    let relaunched = launchApp(on: url)
    relaunched.show(.tags)
    #expect(relaunched.tags.isEmpty)
    #expect(relaunched.tagItems(of: bank).isEmpty)
  }
}
