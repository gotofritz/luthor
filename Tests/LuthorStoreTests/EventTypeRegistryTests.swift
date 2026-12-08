import Foundation
import LuthorDomain
import Testing

@testable import LuthorStore

@Suite("Given the one table that registers the event types")
struct EventTypeRegistryTests {
  @Test("each row has its own name and its own payload type")
  func rowsAreDistinct() {
    let entries = EventTypeRegistry.entries

    #expect(Set(entries.map(\.name)).count == entries.count)
    #expect(Set(entries.map(\.payloadType)).count == entries.count)
  }

  @Test("every golden event is written under the type it was read from, so the table is the only place a type is named")
  func goldenEventsKeepTheirType() throws {
    for line in try GoldenLogFixture.lines {
      let event = try #require(try EventLine.decodeIfKnown(line))
      let written = try #require(
        JSONSerialization.jsonObject(with: Data(EventLine.encode(event).utf8)) as? [String: Any])
      let original = try #require(JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])

      #expect(written["type"] as? String == original["type"] as? String)
      #expect(EventTypeRegistry.entry(for: event.payload)?.name == original["type"] as? String)
    }
  }

  @Test("a name the table does not hold is not a known type")
  func unknownNameIsNotRegistered() {
    #expect(EventTypeRegistry.entry(named: "TaskSnoozed") == nil)
  }
}
