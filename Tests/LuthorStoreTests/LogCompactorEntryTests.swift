import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the log is compacted with tasks that have a mode and entries")
struct LogCompactorEntryTests {
  @Test(
    "the mode and the entries of a task, in order, with their ticks, days and minutes, are carried over",
    .scenario("log-compaction", "Mode and entries"))
  func modeAndEntriesAreCarriedOver() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    let events: [EventEnvelope] = [
      captured("t1", "write report", id: "e1", lamport: 1),
      modeSet("t1", .multiple, id: "e2", lamport: 2),
      entrySet("n1", task: "t1", "outline", done: true, id: "e3", lamport: 3),
      entrySet("n2", task: "t1", "draft", done: false, on: "2026-10-19", at: 873, minutes: 45, id: "e4", lamport: 4),
      entrySet("n3", task: "t1", "stray", id: "e5", lamport: 5),
      entryRemoved("n3", task: "t1", id: "e6", lamport: 6),
      captured("t2", "standing job", id: "e7", lamport: 7),
      modeSet("t2", .multiple, id: "e8", lamport: 8),
      completed("t2", id: "e9", on: "2026-10-19", lamport: 9),
    ]
    try config.makeEventLog().append(events)
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.mode(of: TaskID("t1")) == .multiple)
    #expect(after.entries(of: TaskID("t1")) == before.entries(of: TaskID("t1")))
    #expect(after.entries(of: TaskID("t1")).map(\.text) == ["outline", "draft"])
    #expect(after.mode(of: TaskID("t2")) == .multiple)
  }
}
