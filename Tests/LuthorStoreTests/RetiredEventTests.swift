import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the log still holds the events the series, steps and blocks model retired")
struct RetiredEventTests {
  private static let lines = [
    #"{"data":{"isAdHoc":true,"taskID":"t2"},"device":"mac","id":"e56","lamport":56,"type":"TaskAdHocSet"}"#,
    #"{"data":{"next":"r2","previous":"t2"},"device":"mac","id":"e57","lamport":57,"type":"TaskRecycled"}"#,
    #"{"data":{"origin":"t1","taskID":"c1"},"device":"phone","id":"e58","lamport":58,"type":"TaskSplitOff"}"#,
    #"{"data":{"blockID":"b1","contextID":"default","date":"2026-10-19","end":810,"start":750,"title":"Lunch"},"device":"mac","id":"e42","lamport":42,"type":"DayBlockSet"}"#,
    #"{"data":{"blockID":"b1"},"device":"mac","id":"e43","lamport":43,"type":"DayBlockRemoved"}"#,
    #"{"data":{"date":"2026-10-19","minutes":30,"sessionID":"s1","start":540,"taskID":"t1"},"device":"mac","id":"e44","lamport":44,"type":"TaskSessionSet"}"#,
    #"{"data":{"sessionID":"s1"},"device":"mac","id":"e45","lamport":45,"type":"TaskSessionRemoved"}"#,
  ]

  private static let names: Set<String> = [
    "TaskAdHocSet", "TaskRecycled", "TaskSplitOff", "DayBlockSet", "DayBlockRemoved", "TaskSessionSet",
    "TaskSessionRemoved",
  ]

  @Test(
    "their lines are skipped as unknown events, not reported as damage, and stay in the file",
    .scenario("log-compaction", "Retired lines are skipped"))
  func linesAreSkipped() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let kept = try EventLine.encode(captured("t1", "buy milk", id: "e1", lamport: 1))
    try ([kept] + Self.lines).joined(separator: "\n").appending("\n")
      .write(to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))

    let read = try log.readReportingProblems()

    #expect(read.events == [captured("t1", "buy milk", id: "e1", lamport: 1)])
    #expect(read.problems.isEmpty)
    #expect(Set(EventLine.knownTypes).isDisjoint(with: Self.names))
    #expect(try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8).contains("TaskRecycled"))
  }
}
