import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the log is compacted with blocks on the calendar")
struct LogCompactorBlockTests {
  @Test(
    "the blocks of tasks and untracked blocks, ticked ones included, are carried over; those of a deleted task are not",
    .scenario("log-compaction", "Blocks"))
  func blocksAreCarriedOver() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    let events: [EventEnvelope] = [
      captured("t1", "milk", id: "e1", lamport: 1),
      captured("t2", "gone", id: "e2", lamport: 2),
      taskBlockSet("k1", task: "t1", 540, 600, on: "2026-10-19", id: "e3", lamport: 3),
      taskBlockSet("k2", task: "t1", 780, 840, on: "2026-10-20", id: "e4", lamport: 4),
      taskBlockSet("k3", task: "t2", 780, 840, on: "2026-10-20", id: "e5", lamport: 5),
      untrackedBlockSet("k4", "Lunch", 720, 780, on: "2026-10-19", id: "e6", lamport: 6),
      blockTicked("k1", id: "e7", lamport: 7),
      taskDeleted("t2", id: "e8", lamport: 8),
    ]
    try config.makeEventLog().append(events)
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.firstDifferenceInPlanAndReview(from: before) == nil)
    #expect(after.blocks(of: TaskID("t1")).map(\.block.start) == [540, 780])
    #expect(after.blocks(of: TaskID("t1"), on: date("2026-10-19")).map(\.isDone) == [true])
    #expect(after.blocks(in: .default, on: date("2026-10-19")).map(\.title) == ["Lunch"])
  }
}
