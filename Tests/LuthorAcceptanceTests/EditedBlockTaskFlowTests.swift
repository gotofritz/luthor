import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given a task with two blocks on a day")
struct RenamedBlockTaskFlowTests {
  @Test("renaming the task gives both blocks the new title")
  func renamingTheTaskRetitlesBothBlocks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.setMode(report, to: .multiple)
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)
    #expect(library.planSlots.map(\.entry.task.title) == ["draft report", "draft report"])

    library.rename(report, to: "draft report 2")

    #expect(library.planSlots.map(\.entry.task.title) == ["draft report 2", "draft report 2"])
  }

  @Test("the card's planned time is the start of the first block that is not done")
  func plannedTimeIsTheFirstOpenBlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.setMode(report, to: .multiple)
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)
    let first = try #require(library.planSlots.first { $0.start == 545 }?.blockID)

    library.tickBlock(first)

    #expect(library.plannedStart(of: report) == 605)
  }

  @Test("changing the task's estimate gives each open block the new length")
  func changingTheEstimateResizesTheBlocks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.setMode(report, to: .multiple)
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)

    library.estimate(report, as: 120)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map { $0.end - $0.start } == [120, 120])
  }

  @Test("with a start set from the card, an estimate change resizes both blocks")
  func estimateChangeAfterCardStart() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.setMode(report, to: .multiple)
    library.addToPlan(report)
    library.setPlannedStart(report, to: 545)
    library.addAnotherBlock(of: report)
    #expect(library.planSlots.count == 2)

    library.estimate(report, as: 120)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map { $0.end - $0.start } == [120, 120])
  }
}
