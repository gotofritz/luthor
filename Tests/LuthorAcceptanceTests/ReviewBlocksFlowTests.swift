import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Closing a day's review ticks the blocks that ended, with the default outcome, so nothing is completed when a
// block ends but only when the user confirms the day. The ones the user unticks are left as they are and carry over.
// Monday 2026-10-19 is planned; the window is opened on Tuesday to review it.

@MainActor
@Suite("Given a day with three blocks that have ended")
struct ReviewEndedBlocksFlowTests {
  private func plannedMonday(on url: URL) throws -> [TaskID] {
    let library = launchApp(on: url)
    library.show(.today)
    var tasks: [TaskID] = []
    for (title, start) in [("write report", 540), ("call bank", 600), ("tidy desk", 660)] {
      library.capture("\(title) !b 30m")
      let task = try library.task(title)
      library.addToPlan(task)
      library.place(task, atMinute: start)
      tasks.append(task)
    }
    return tasks
  }

  @Test(
    "the review lists them ticked, and closing it completes those left ticked, a relaunch keeps that",
    .scenario("daily-review", "Closing ticks them"))
  func closingTheReviewTicksThem() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    _ = try plannedMonday(on: url)
    let library = launchApp(on: url, today: date("2026-10-20"))
    library.showDay(date("2026-10-19"))
    library.show(.review)

    #expect(library.review.endedBlocks.count == 3)
    #expect(library.review.endedBlocks.allSatisfy { library.isConfirmed($0.block.id) })
    library.reviewDay(note: "")

    #expect(library.review.done.count == 3)
    #expect(library.review.notDone.isEmpty)
    #expect(library.review.endedBlocks.isEmpty)
    let relaunched = launchApp(on: url, today: date("2026-10-20"))
    relaunched.showDay(date("2026-10-19"))
    relaunched.show(.review)
    #expect(relaunched.review.done.count == 3)
    #expect(relaunched.review.isReviewed)
  }

  @Test(
    "one unticked in the review is left as it is and carries over to the day after",
    .scenario("daily-review", "An exception"))
  func anExceptionCarriesOver() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let tasks = try plannedMonday(on: url)
    let library = launchApp(on: url, today: date("2026-10-20"))
    library.showDay(date("2026-10-19"))
    library.show(.review)
    let exception = try #require(library.review.endedBlocks.first { $0.task.id == tasks[1] }).block.id

    library.toggleReviewBlock(exception)
    #expect(!library.isConfirmed(exception))
    library.reviewDay(note: "")

    let done = Set(library.review.done.map(\.task.id))
    #expect(done == Set([tasks[0], tasks[2]]))
    #expect(library.review.notDone.map(\.task.id) == [tasks[1]])
    library.show(.today)
    // The two that were ticked stay open but are on no day any more (a task is on the days of what is not ticked), so
    // only the exception is a leftover.
    #expect(Set(library.carryOver.map(\.entry.task.id)) == Set([tasks[1]]))
    #expect(library.carryOver.first { $0.entry.task.id == tasks[1] }?.plannedFor == date("2026-10-19"))
  }

  @Test(
    "Undo takes the ticks back: the blocks are ended and not ticked again (closing a review itself cannot be undone)",
    .scenario("daily-review", "Undo"))
  func undoTakesTheTicksBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    _ = try plannedMonday(on: url)
    let library = launchApp(on: url, today: date("2026-10-20"))
    library.showDay(date("2026-10-19"))
    library.show(.review)
    library.reviewDay(note: "")

    library.undo()

    #expect(library.review.endedBlocks.count == 3)
    #expect(library.review.done.isEmpty)
  }
}
