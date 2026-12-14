import Foundation
import LuthorDomain
import Yams

/// The tasks and projects as YAML text, for a copy that does not depend on the app, and the way back in.
///
/// ```
/// format: 1
/// contexts: [{id: default, name: Default}]
/// tags: []
/// items:
///   - id: t1
///     title: Buy milk
///     context: default
///     status: open
/// ```
public enum LibraryText {
  /// The most an import reads: a text or file above this is refused. Years of heavy use stay far below it.
  public static let maxBytes = 32 * 1024 * 1024
  /// The longest title, name or person an import accepts, in characters.
  public static let maxTitleLength = 1_000
  /// The longest notes or entry an import accepts, in characters.
  public static let maxNotesLength = 100_000

  public static func export(_ library: LibraryExport) throws(EventLogError) -> String {
    let encoder = YAMLEncoder()
    encoder.options.sortKeys = true
    do {
      return try encoder.encode(library)
    } catch {
      throw .ioFailure("cannot write the export: \(error)")
    }
  }

  /// The text of the file at `url`, refused when it is above `maxBytes`, before it is read.
  public static func read(contentsOf url: URL) throws(EventLogError) -> String {
    do {
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      guard size <= maxBytes else { throw EventLogError.ioFailure(tooBig(size)) }
      return try String(contentsOf: url, encoding: .utf8)
    } catch let error as EventLogError {
      throw error
    } catch {
      throw .ioFailure("cannot read the file: \(error)")
    }
  }

  /// A text of a newer format, or one that is not an export, is an error; so is one that is too big, that uses
  /// aliases (which can make a small text expand without end), or that has an over-long field.
  public static func library(from text: String) throws(EventLogError) -> LibraryExport {
    guard text.utf8.count <= maxBytes else { throw .ioFailure(tooBig(text.utf8.count)) }
    let library: LibraryExport
    do {
      if let root = try Yams.compose(yaml: text), usesAlias(root) {
        throw EventLogError.ioFailure("an export has no aliases (*name); this one uses them")
      }
      library = try YAMLDecoder().decode(LibraryExport.self, from: text)
    } catch let error as EventLogError {
      throw error
    } catch {
      throw .ioFailure("not a readable export: \(error)")
    }
    guard library.format == LibraryExport.formatVersion else {
      throw .ioFailure(
        "export format \(library.format) is not supported; this build reads format \(LibraryExport.formatVersion)")
    }
    try checkLengths(of: library)
    return library
  }

  private static func tooBig(_ bytes: Int) -> String {
    "the export is \(bytes / 1_048_576) MB; an import reads at most \(maxBytes / 1_048_576) MB"
  }

  /// Whether an alias is used. The parser hands an alias the very node its anchor named, with the same place in
  /// the text, so a node met twice is an alias. The walk stops at the first one, before an alias could make it
  /// long, and otherwise meets each node of the text once.
  private static func usesAlias(_ root: Node) -> Bool {
    struct Place: Hashable {
      let kind: Int
      let line: Int
      let column: Int
    }
    var seen: Set<Place> = []
    var pending = [root]
    while let node = pending.popLast() {
      let kind: Int
      switch node {
      case .scalar: kind = 0
      case .mapping(let mapping):
        kind = 1
        for pair in mapping { pending.append(pair.key) }
        for pair in mapping { pending.append(pair.value) }
      case .sequence(let sequence):
        kind = 2
        pending.append(contentsOf: sequence)
      case .alias: return true
      }
      if let mark = node.mark, !seen.insert(Place(kind: kind, line: mark.line, column: mark.column)).inserted {
        return true
      }
    }
    return false
  }

  private static func checkLengths(of library: LibraryExport) throws(EventLogError) {
    func check(_ text: String?, _ limit: Int, _ what: String) throws(EventLogError) {
      if let text, text.count > limit {
        throw .ioFailure("a \(what) of \(text.count) characters is over the limit of \(limit)")
      }
    }
    for context in library.contexts { try check(context.name, maxTitleLength, "context name") }
    for tag in library.tags { try check(tag.name, maxTitleLength, "tag name") }
    for setting in library.settings ?? [] { try check(setting.value, maxTitleLength, "setting") }
    for item in library.items {
      try check(item.title, maxTitleLength, "title")
      try check(item.notes, maxNotesLength, "note")
      try check(item.delegated?.person, maxTitleLength, "person")
      for entry in item.entries ?? [] { try check(entry.text, maxNotesLength, "entry") }
    }
  }
}
