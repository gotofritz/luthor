import Foundation
import Testing

@testable import LuthorStore

@Suite("Given the event reference in docs/event-reference.md")
struct EventReferenceTests {
  /// The reference's text, found from this file: the package does not bundle `docs/`.
  private static func reference() throws -> String {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent()
    return try String(contentsOf: root.appendingPathComponent("docs/event-reference.md"), encoding: .utf8)
  }

  /// The entries by type: the lines under a `### \`Type\`` heading, up to the next heading.
  private static func entries() throws -> [String: [String]] {
    var entries: [String: [String]] = [:]
    var current: String?
    for line in try reference().split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
      if line.hasPrefix("### `"), line.hasSuffix("`") {
        current = String(line.dropFirst(5).dropLast())
        entries[current ?? "", default: []] = []
      } else if line.hasPrefix("#") {
        current = nil
      } else if let name = current {
        entries[name, default: []].append(line)
      }
    }
    return entries
  }

  /// `Fixtures/frozen-event-fields.txt`: the fields of each type, as written in the log.
  private static func frozenFields() throws -> [String: [String]] {
    guard
      let url = Bundle.module.url(forResource: "frozen-event-fields", withExtension: "txt", subdirectory: "Fixtures")
    else { throw CocoaError(.fileNoSuchFile) }
    var fields: [String: [String]] = [:]
    for line in try String(contentsOf: url, encoding: .utf8).split(separator: "\n") {
      let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
      fields[parts[0]] = parts[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }
    return fields
  }

  @Test("every registered event type has an entry, so the reference cannot fall behind")
  func everyTypeHasAnEntry() throws {
    let documented = Set(try Self.entries().keys)
    let missing = EventTypeRegistry.entries.map(\.name).filter { !documented.contains($0) }

    #expect(missing.isEmpty, "add these event types to docs/event-reference.md: \(missing)")
  }

  @Test("no entry describes a type the registry does not hold")
  func noEntryWithoutAType() throws {
    let registered = Set(EventTypeRegistry.entries.map(\.name))
    let stray = try Self.entries().keys.filter { !registered.contains($0) }.sorted()

    #expect(stray.isEmpty, "these entries in docs/event-reference.md have no event type: \(stray)")
  }

  @Test("each entry has a row in its table for every field of the type")
  func everyFieldHasARow() throws {
    let entries = try Self.entries()
    for (type, fields) in try Self.frozenFields() {
      let rows = Set((entries[type] ?? []).compactMap(Self.field(ofRow:)))
      let missing = fields.filter { !rows.contains($0) }

      #expect(missing.isEmpty, "\(type) in docs/event-reference.md lacks a row for the fields \(missing)")
    }
  }

  @Test("the reference does not call itself incomplete")
  func notIncomplete() throws {
    #expect(!(try Self.reference().contains("This reference is incomplete")))
  }

  /// The field a table row is about, from a row such as ``| `title` | string | … |``.
  private static func field(ofRow line: String) -> String? {
    guard line.hasPrefix("| `") else { return nil }
    return line.dropFirst(3).prefix { $0 != "`" }.description
  }
}
