import Foundation
import LuthorDomain
import LuthorStore

/// A synthetic event log, frozen with the event format (`Fixtures/golden-log.jsonl`): one line for every event
/// type, with every optional field present on some line. It must always decode and replay. A change that breaks
/// it breaks old logs, so fix the change, never the file. A new event type adds a line to it.
enum GoldenLogFixture {
  static var lines: [String] {
    get throws {
      guard let url = Bundle.module.url(forResource: "golden-log", withExtension: "jsonl", subdirectory: "Fixtures")
      else { throw CocoaError(.fileNoSuchFile) }
      return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
    }
  }

  /// The events of every line; a line this build does not know is an error, as the golden log has none.
  static func events() throws -> [EventEnvelope] {
    var events: [EventEnvelope] = []
    for line in try lines {
      guard let event = try EventLine.decodeIfKnown(line) else { throw CocoaError(.coderInvalidValue) }
      events.append(event)
    }
    return events
  }

  /// What replaying the golden log must give, as the YAML copy of the library (`Fixtures/golden-state.yaml`).
  /// A change to how an event is read that moves any of it changes what an old log means: fix the change.
  static var expectedState: String {
    get throws {
      guard let url = Bundle.module.url(forResource: "golden-state", withExtension: "yaml", subdirectory: "Fixtures")
      else { throw CocoaError(.fileNoSuchFile) }
      return try String(contentsOf: url, encoding: .utf8)
    }
  }
}
