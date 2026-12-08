import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a start date event is written to the log")
struct DeferUntilLineTests {
  @Test("a TaskDeferUntilSet is one sorted JSON object with the day as text")
  func taskDeferUntilSetIsOneSortedJSONObject() throws {
    let line = try EventLine.encode(deferUntilSet("t1", on: "2026-10-23", id: "e1", lamport: 1))

    #expect(
      line
        == #"{"data":{"date":"2026-10-23","taskID":"t1"},"device":"mac","id":"e1","lamport":1,"type":"TaskDeferUntilSet"}"#
    )
  }

  @Test("clearing a start date has no date field")
  func clearingHasNoDateField() throws {
    let line = try EventLine.encode(deferUntilSet("t1", on: nil, id: "e2", lamport: 2))

    #expect(
      line == #"{"data":{"taskID":"t1"},"device":"mac","id":"e2","lamport":2,"type":"TaskDeferUntilSet"}"#)
  }

  @Test(
    "each decodes back to the same event",
    arguments: [deferUntilSet("t1", on: "2026-10-23"), deferUntilSet("t1", on: nil)])
  func lineDecodesBackToTheSameEvent(event: EventEnvelope) throws {
    #expect(try EventLine.decode(EventLine.encode(event)) == event)
  }
}
