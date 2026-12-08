import Foundation
import LuthorDomain
import LuthorStore
import Testing

@Suite("Given the list of payload fields frozen with the event format")
struct FrozenEventFieldsTests {
  /// `Fixtures/frozen-event-fields.txt`: one line for each type, `Type: field, field`, with the names as written
  /// in the log.
  private func frozen() throws -> [String: Set<String>] {
    guard
      let url = Bundle.module.url(forResource: "frozen-event-fields", withExtension: "txt", subdirectory: "Fixtures")
    else { throw CocoaError(.fileNoSuchFile) }
    var listed: [String: Set<String>] = [:]
    for line in try String(contentsOf: url, encoding: .utf8).split(separator: "\n") {
      let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
      guard parts.count == 2 else { throw CocoaError(.coderInvalidValue) }
      listed[parts[0]] = Set(parts[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
    }
    return listed
  }

  private struct Written {
    let type: String
    let fields: Set<String>
    let stored: Int
  }

  /// Each type of the golden log written the way this build writes it: the payload fields as written on any of its
  /// lines, and how many stored properties its payload has. The golden log has every optional field present on some
  /// line, so every field of every type shows.
  private func written() throws -> [Written] {
    var fields: [String: Set<String>] = [:]
    var stored: [String: Int] = [:]
    for event in try GoldenLogFixture.events() {
      let object = try JSONSerialization.jsonObject(with: Data(EventLine.encode(event).utf8))
      let line = try #require(object as? [String: Any])
      let data = try #require(line["data"] as? [String: Any])
      let payload = try #require(Mirror(reflecting: event.payload).children.first)
      let type = try #require(line["type"] as? String)
      fields[type, default: []].formUnion(data.keys)
      stored[type] = Mirror(reflecting: payload.value).children.count
    }
    return fields.map { Written(type: $0.key, fields: $0.value, stored: stored[$0.key] ?? 0) }
  }

  @Test("every event type is listed once, and nothing else")
  func everyTypeIsListed() throws {
    #expect(Set(try frozen().keys) == Set(EventLine.knownTypes))
  }

  @Test("no frozen field has been renamed or removed")
  func noFrozenFieldIsGone() throws {
    let listed = try frozen()
    for event in try written() {
      let missing = (listed[event.type] ?? []).subtracting(event.fields)

      #expect(missing.isEmpty, "\(event.type) lost fields, which breaks old logs: \(missing.sorted())")
    }
  }

  @Test("a field added to a payload is added to the list, on purpose")
  func everyFieldIsListed() throws {
    let listed = try frozen()
    for event in try written() {
      let unlisted = event.fields.subtracting(listed[event.type] ?? [])

      #expect(
        unlisted.isEmpty, "add these fields of \(event.type) to Fixtures/frozen-event-fields.txt: \(unlisted.sorted())")
    }
  }

  @Test("a payload has no stored property the list does not name, even one the golden log never writes")
  func noUnlistedStoredProperty() throws {
    let listed = try frozen()
    for event in try written() {
      #expect(event.stored == listed[event.type]?.count, "\(event.type) holds \(event.stored) fields; the list differs")
    }
  }
}
