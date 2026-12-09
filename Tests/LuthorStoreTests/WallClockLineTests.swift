import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

private func stamped(_ seconds: Int64, id: String = "e1") -> EventEnvelope {
  let event = captured("t1", "buy milk", id: id, lamport: 1)
  return EventEnvelope(
    id: event.id, deviceID: event.deviceID, lamport: event.lamport, payload: event.payload,
    writtenAt: Timestamp(secondsSince1970: seconds))
}

@Suite("When an event is written with the time it was written")
struct WallClockLineTests {
  @Test("the line carries it as UTC text in an at field")
  func lineCarriesTheTimeAsText() throws {
    let line = try EventLine.encode(stamped(1_796_816_221))

    #expect(
      line
        == #"{"at":"2026-12-09T11:37:01Z","data":{"contextID":"default","taskID":"t1","title":"buy milk"},"device":"mac","id":"e1","lamport":1,"type":"TaskCaptured"}"#
    )
  }

  @Test("without a time there is no at field")
  func noTimeNoField() throws {
    let line = try EventLine.encode(captured("t1", "buy milk"))

    #expect(!line.contains("\"at\""))
  }

  @Test(
    "the time text reads back to the same second",
    arguments: [
      (0, "1970-01-01T00:00:00Z"), (1_796_816_221, "2026-12-09T11:37:01Z"),
      (1_709_164_799, "2024-02-28T23:59:59Z"), (1_709_251_199, "2024-02-29T23:59:59Z"),
      (951_782_400, "2000-02-29T00:00:00Z"), (-1, "1969-12-31T23:59:59Z"),
      (253_402_300_799, "9999-12-31T23:59:59Z"),
    ] as [(Int64, String)])
  func roundTripsTheSecond(seconds: Int64, text: String) throws {
    let line = try EventLine.encode(stamped(seconds))

    #expect(line.contains("\"at\":\"\(text)\""))
    #expect(try EventLine.decode(line).writtenAt == Timestamp(secondsSince1970: seconds))
  }

  @Test("an event decodes back to itself, time included")
  func decodesBackToTheSameEvent() throws {
    let event = stamped(1_796_816_221)

    #expect(try EventLine.decode(EventLine.encode(event)) == event)
  }

  @Test("a line without the field, as every line written before it, decodes with no time")
  func oldLineHasNoTime() throws {
    let line =
      #"{"data":{"contextID":"default","taskID":"t1","title":"buy milk"},"device":"mac","id":"e1","lamport":1,"type":"TaskCaptured"}"#

    #expect(try EventLine.decode(line).writtenAt == nil)
  }

  @Test(
    "a time that is not the text this build writes makes the line damaged",
    arguments: [
      "yesterday", "2026-12-09 11:37:01", "2026-12-09T11:37:01", "2026-12-09T11:37:01+01:00",
      "2026-13-09T11:37:01Z", "2026-02-30T11:37:01Z", "2026-12-09T24:00:00Z", "2026-12-09T11:60:01Z",
      "2026-12-09T11:37:60Z", "0000-12-09T11:37:01Z", "",
    ])
  func malformedTimeIsDamage(text: String) {
    let line =
      #"{"at":""# + text
      + #"","data":{"contextID":"default","taskID":"t1","title":"buy milk"},"device":"mac","id":"e1","lamport":1,"type":"TaskCaptured"}"#

    #expect(throws: EventLogError.self) { try EventLine.decode(line) }
  }

  @Test("a time that has no four-digit year cannot be written, and nothing is appended")
  func unwritableTimeIsRefused() throws {
    #expect(throws: EventLogError.self) { try EventLine.encode(stamped(253_402_300_800)) }
    #expect(throws: EventLogError.self) { try EventLine.encode(stamped(Int64.min)) }
  }

  @Test("the time survives the file")
  func timeSurvivesTheFile() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    let event = stamped(1_796_816_221)

    try log.append([event, captured("t2", "pay rent", id: "e2", lamport: 2)])

    #expect(try log.readAll().map(\.writtenAt) == [event.writtenAt, nil])
  }
}
