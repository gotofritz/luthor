import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a known event holds a value this build does not know")
struct UnknownValueTests {
  private static let lines: [(String, String)] = [
    (
      "priority",
      #"{"data":{"priority":"D","taskID":"t1"},"device":"mac","id":"e9","lamport":9,"type":"TaskPrioritized"}"#
    ),
    (
      "project kind",
      #"{"data":{"kind":"ranked","taskID":"p1"},"device":"mac","id":"e9","lamport":9,"type":"TaskKindChanged"}"#
    ),
    (
      "captured kind",
      #"{"data":{"contextID":"default","kind":"ranked","taskID":"p1","title":"x"},"device":"mac","id":"e9","lamport":9,"type":"TaskCaptured"}"#
    ),
    (
      "repeat unit",
      #"{"data":{"rule":{"afterCompletion":false,"every":1,"unit":"fortnight","weekdays":[]},"taskID":"t1"},"device":"mac","id":"e9","lamport":9,"type":"TaskRepeatSet"}"#
    ),
    (
      "repeat weekday",
      #"{"data":{"rule":{"afterCompletion":false,"every":1,"unit":"week","weekdays":["funday"]},"taskID":"t1"},"device":"mac","id":"e9","lamport":9,"type":"TaskRepeatSet"}"#
    ),
  ]

  @Test(
    "it is skipped like an unknown event type, not reported as damaged",
    .scenario("event-log", "An unknown enum value"), arguments: lines)
  func skippedNotDamaged(_ name: String, _ line: String) throws {
    #expect(try EventLine.decodeIfKnown(line) == nil)
  }

  @Test("the line stays in the file and the events around it are read", arguments: lines)
  func lineStaysInTheFile(_ name: String, _ line: String) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let first = try EventLine.encode(captured("t1", "buy milk", id: "e1", lamport: 1))
    try (first + "\n" + line + "\n").write(
      to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))

    #expect(try log.readAll() == [captured("t1", "buy milk", id: "e1", lamport: 1)])
    try log.append([captured("t2", "pay rent", id: "e2", lamport: 10)])
    let text = try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8)
    #expect(text.contains(line))
  }

  @Test("a damaged value of a known type is still an error")
  func damagedIsStillAnError() {
    let line = #"{"data":{"priority":5,"taskID":"t1"},"device":"mac","id":"e9","lamport":9,"type":"TaskPrioritized"}"#
    #expect(throws: EventLogError.unreadableLine(0)) { try EventLine.decodeIfKnown(line) }
  }
}
