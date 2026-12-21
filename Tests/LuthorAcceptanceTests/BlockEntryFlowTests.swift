import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A block of a series or of a task in steps is tied to an entry of its History: ticking one ticks the other, and the
// Hour grid never makes an entry without a block. Monday 2026-10-19 is the day the window is launched on.

@MainActor
@Suite("Given a task with two entries and a block for each on the day shown")
struct BlockEntryTickFlowTests {
  private func seriesWithTwoBlocks(on url: URL) throws -> (LibraryViewModel, TaskID) {
    let library = launchApp(on: url)
    library.capture("water plants !b 30m")
    library.show(.today)
    library.showNextDay()
    let plants = try library.task("water plants")
    library.addToPlan(plants)
    library.addEntry(to: plants, text: "morning")
    library.addEntry(to: plants, text: "evening")
    library.addBlock(forTask: plants, start: 540, end: 570)
    library.addBlock(forTask: plants, start: 600, end: 630)
    return (library, plants)
  }

  @Test("ticking a block on a day that is not today ticks its own entry and clicking again unticks it, adding none")
  func tickingTwiceTogglesAndAddsNoEntry() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let (library, plants) = try seriesWithTwoBlocks(on: dir.file("events.jsonl"))
    let blocks = library.planSlots.sorted { $0.start < $1.start }.compactMap(\.blockID)
    #expect(library.entries(of: plants).count == 2)

    library.toggleBlock(blocks[1])
    #expect(library.entries(of: plants).map(\.isDone) == [false, true])
    #expect(library.entries(of: plants).last?.date == date("2026-10-20"))
    #expect(library.planDone.compactMap(\.blockID) == [blocks[1]])

    library.toggleBlock(blocks[1])
    #expect(library.entries(of: plants).map(\.isDone) == [false, false])
    #expect(library.planDone.isEmpty)
    #expect(library.entries(of: plants).count == 2)
  }

  @Test("ticking an entry in the list ticks its block, and its line shows the block's times either way")
  func tickingTheEntryTicksTheBlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let (library, plants) = try seriesWithTwoBlocks(on: dir.file("events.jsonl"))
    let first = try #require(library.entries(of: plants).first)
    #expect(library.detail(of: first, in: plants) == "2026-10-20 09:00 30m")

    library.setEntry(first.id, of: plants, done: true)

    #expect(library.planDone.count == 1)
    #expect(library.detail(of: first, in: plants) == "2026-10-20 09:00 30m")
  }

  @Test("Task finished completes the series, and the relaunched app has it among the completed")
  func taskFinishedCompletesTheSeries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let (library, plants) = try seriesWithTwoBlocks(on: url)

    library.finishTask(plants)

    let relaunched = launchApp(on: url)
    #expect(relaunched.tasks.isEmpty)
    relaunched.showCompleted = true
    #expect(relaunched.completedTaskIDs == [plants])
  }
}

@MainActor
@Suite("Given a standalone task planned for a day with a block")
struct CardBlockFlowTests {
  @Test("a new Planned for day takes the block along and the estimate resizes it, as the card says")
  func cardChangesFollowTheBlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 540, end: 600)

    library.estimate(report, as: 90)
    library.schedule(report, on: date("2026-10-22"), keepingStart: true)

    #expect(library.planSlots.isEmpty)
    library.showNextDay()
    library.showNextDay()
    #expect(library.planSlots.map(\.start) == [540])
    #expect(library.planSlots.map(\.end) == [630])
    #expect(library.scheduledDate(of: report) == date("2026-10-22"))
  }
}
