import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A task in steps mode is one task with steps. "Split into steps" in Edit Times cuts a planned task into two steps
// with a block each, no copy. Ticking a block ticks its step: Done for now leaves the task open, Finished completes
// it, and the last open step defaults to Finished. The day is the one after Monday 2026-10-19, so the clock does not
// choose the times.

@MainActor
private func splitReport(on url: URL) throws -> (library: LibraryViewModel, report: TaskID) {
  let library = launchApp(on: url)
  library.capture("write report !a 60m")
  library.show(.today)
  library.showNextDay()
  let report = try library.task("write report")
  library.addToPlan(report)
  library.place(report, atMinute: 540)
  var form = try #require(library.timesForm(ofTask: report))
  form.setSplits(true)
  library.applyTimes(form, toTask: report)
  return (library, report)
}

@MainActor
@Suite("Given a task split into two steps on the same day")
struct SplitIntoStepsFlowTests {
  @Test("it is one task with two steps and a block each, which a relaunch keeps")
  func oneTaskTwoStepsTwoBlocks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")

    let (library, report) = try splitReport(on: url)

    #expect(library.tasks.map(\.id) == [report])
    #expect(library.mode(of: report) == .multiple)
    #expect(library.entries(of: report).map(\.text) == ["Step 1", "Step 2"])
    #expect(library.planSlots.map(\.entry.task.id) == [report, report])
    let relaunched = launchApp(on: url)
    #expect(relaunched.entries(of: report).count == 2)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.planSlots.count == 2)
  }

  @Test("ticking the first block ticks its step with the block's times, and the task stays open")
  func tickingTheFirstBlockLeavesTheTaskOpen() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let (library, report) = try splitReport(on: url)
    let first = try #require(library.planSlots.min { $0.start < $1.start })
    let block = try #require(first.blockID)

    #expect(!library.finishesTask(byTicking: block))
    library.tickBlock(block)

    let entries = library.entries(of: report)
    #expect(entries.map(\.isDone) == [true, false])
    #expect(entries.first?.start == first.start)
    #expect(entries.first?.minutes == first.end - first.start)
    #expect(library.tasks.map(\.id) == [report])
    #expect(library.planDone.map(\.blockID) == [block])
    #expect(library.planSlots.count == 1)
    let relaunched = launchApp(on: url)
    #expect(relaunched.entries(of: report).map(\.isDone) == [true, false])
    #expect(relaunched.tasks.map(\.id) == [report])
  }

  @Test("ticking the last block keeps the task open, and Task finished ends it")
  func theLastStepLeavesTheTaskOpen() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let (library, report) = try splitReport(on: dir.file("events.jsonl"))
    let blocks = library.planSlots.sorted { $0.start < $1.start }.compactMap(\.blockID)
    library.tickBlock(blocks[0])
    #expect(!library.finishesTask(byTicking: blocks[1]))

    library.tickBlock(blocks[1])
    #expect(library.tasks.map(\.id) == [report])
    #expect(library.entries(of: report).map(\.isDone) == [true, true])

    library.finishTask(report)

    // The finished task stands on today's calendar, done, so it is still listed, as completed.
    #expect(library.tasks.filter { !library.completedTaskIDs.contains($0.id) }.isEmpty)
    #expect(library.completedTaskIDs.contains(report))
    #expect(library.plan.entries.isEmpty)
  }

  @Test(
    "finishing with a step still open drops it, and Undo brings it back",
    .scenario("entries-and-steps", "Finishing drops the open steps"))
  func finishingDropsTheOpenStep() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let (library, report) = try splitReport(on: dir.file("events.jsonl"))
    let blocks = library.planSlots.sorted { $0.start < $1.start }.compactMap(\.blockID)

    library.tickBlock(blocks[0], as: .finished)

    #expect(library.tasks.filter { !library.completedTaskIDs.contains($0.id) }.isEmpty)
    #expect(library.completedTaskIDs.contains(report))
    #expect(library.entries(of: report).map(\.text) == ["Step 1"])
    library.undo()
    #expect(library.tasks.map(\.id) == [report])
    #expect(library.entries(of: report).map(\.text) == ["Step 1", "Step 2"])
  }
}
