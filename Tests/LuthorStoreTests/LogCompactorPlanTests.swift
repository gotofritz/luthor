import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a log with start times and finished tasks is compacted")
struct LogCompactorPlanTests {
  private func configuration(logAt file: URL) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": file.path], home: file.deletingLastPathComponent())
  }

  @Test("a start time set the old way and cleared by planning the task again does not come back")
  func aClearedStartTimeStaysCleared() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), scheduled("t1", on: "2026-10-20", id: "e2", lamport: 2),
      startSet("t1", 540, on: "2026-10-20", id: "e3", lamport: 3), unscheduled("t1", id: "e4", lamport: 4),
      scheduled("t1", on: "2026-10-20", id: "e5", lamport: 5),
      captured("t2", "post", id: "e6", lamport: 6), scheduled("t2", on: "2026-10-21", id: "e7", lamport: 7),
      startSet("t2", 600, on: "2026-10-21", id: "e8", lamport: 8),
    ])

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == nil)
    #expect(after.startMinute(of: TaskID("t2"), on: date("2026-10-21")) == 600)
  }

  @Test("a start time left on a task that was done, dropped or handed over does not stop a compaction")
  func aStartTimeOfAFinishedTaskIsNoObstacle() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), scheduled("t1", on: "2026-10-20", id: "e2", lamport: 2),
      startSet("t1", 540, on: "2026-10-20", id: "e3", lamport: 3), completed("t1", id: "e4", lamport: 4),
      captured("t2", "post", id: "e5", lamport: 5), scheduled("t2", on: "2026-10-21", id: "e6", lamport: 6),
      startSet("t2", 600, on: "2026-10-21", id: "e7", lamport: 7), dropped("t2", id: "e8", lamport: 8),
    ])

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.export().items.map(\.id.rawValue) == ["t1", "t2"])
  }

  @Test("a year of heavy use, with the tasks done on the days they were planned for, compacts and keeps the days")
  func aYearOfUseCompacts() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(syntheticLog(years: 1))
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(before.export() == after.export())
  }

  @Test("the blocks of a task that was done or dropped afterwards are kept, ticked or not")
  func theBlocksOfAFinishedTaskAreKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), scheduled("t1", on: "2026-10-20", id: "e2", lamport: 2),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-20", id: "e3", lamport: 3),
      blockTicked("b1", id: "e4", lamport: 4), completed("t1", id: "e5", lamport: 5),
      captured("t2", "post", id: "e6", lamport: 6),
      taskBlockSet("b2", task: "t2", 600, 660, on: "2026-10-21", id: "e7", lamport: 7),
      dropped("t2", id: "e8", lamport: 8),
    ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(after.block(BlockID("b1"))?.block.isDone == true)
  }

  @Test("a step split off from a task that was deleted since does not stop a compaction")
  func aStepWhoseOriginIsGoneIsNoObstacle() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), duplicated("t1", as: "t2", id: "e2", lamport: 2),
      splitOff("t2", from: "t1", id: "e3", lamport: 3), taskDeleted("t1", id: "e4", lamport: 4),
    ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(after.steps(of: TaskID("t2")) == [TaskID("t2")])
  }

  @Test("the estimate a task was planned with is kept when it was estimated again afterwards")
  func thePlannedEstimateIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), estimated("t1", as: 30, id: "e2", lamport: 2),
      scheduled("t1", on: "2026-10-20", id: "e3", lamport: 3), estimated("t1", as: 60, id: "e4", lamport: 4),
      captured("t2", "post", id: "e5", lamport: 5), scheduled("t2", on: "2026-10-20", id: "e6", lamport: 6),
      estimated("t2", as: 15, id: "e7", lamport: 7),
    ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(before.export() == after.export())
  }

  @Test("an event matched to a task that was matched to another one since stays unmatched when that one is deleted")
  func aRematchedEventStaysUnmatchedWhenItsTaskIsDeleted() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), captured("t2", "post", id: "e2", lamport: 2),
      calendarEventImported("u1", "meeting", on: "2026-10-20", id: "e3", lamport: 3),
      calendarEventMatched("u1", to: "t1", id: "e4", lamport: 4),
      calendarEventMatched("u1", to: "t2", id: "e5", lamport: 5), taskDeleted("t2", id: "e6", lamport: 6),
    ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
  }

  @Test("an event the log's replay set aside is not carried over to take effect in the rebuilt log")
  func anIgnoredEventStaysIgnored() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      contextCreated("work", "Work", id: "e1", lamport: 1), captured("t1", "milk", id: "e2", lamport: 2),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-20", context: "work", id: "e3", lamport: 3),
      movedToContext("t1", toContext: "work", id: "e4", lamport: 4),
    ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
  }
}
