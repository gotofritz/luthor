import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the tasks and projects are written as YAML text")
struct LibraryTextTests {
  private func goldenExport() throws -> LibraryExport {
    let events = try GoldenLogFixture.events()
    return LibraryState.replay(events).export()
  }

  @Test("the text names its format version", .scenario("text-export-import", "The format is named"))
  func theTextNamesItsFormat() throws {
    #expect(try LibraryText.export(goldenExport()).contains("format: 2"))
  }

  @Test(
    "reading the text gives back what was written",
    .scenario("text-export-import", "Reading gives back what was written"))
  func theTextRoundTrips() throws {
    let export = try goldenExport()

    #expect(try LibraryText.library(from: LibraryText.export(export)) == export)
  }

  @Test(
    "importing the text into an empty library gives the same tasks and projects",
    .scenario("text-export-import", "Reading gives back what was written"))
  func importingGivesTheSameLibrary() throws {
    let export = try goldenExport()
    let text = try LibraryText.export(export)
    let commands = Commands(deviceID: DeviceID("other"), ids: SequentialIDs())

    let events = try commands.importLibrary(LibraryText.library(from: text), log: [])

    #expect(LibraryState.replay(events).export() == export)
  }

  @Test("titles that look like other YAML values stay text", .scenario("text-export-import", "Awkward titles"))
  func awkwardTitlesStayText() throws {
    let titles = ["yes", "null", "2026-10-19", "123", "a: b", "- x", "multi\nline", "  padded  ", "#tag"]
    let items = titles.enumerated().map { index, title in
      ExportedItem(id: TaskID("t\(index)"), title: title, context: .default, notes: title)
    }
    let export = LibraryExport(contexts: [], tags: [], items: items)

    #expect(try LibraryText.library(from: LibraryText.export(export)) == export)
  }

  @Test("a newer format version is refused, not guessed at", .scenario("text-export-import", "A newer format"))
  func aNewerFormatIsRefused() {
    #expect(throws: EventLogError.self) {
      try LibraryText.library(from: "format: 3\ncontexts: []\ntags: []\nitems: []\n")
    }
  }

  @Test("text that is not an export is refused", .scenario("text-export-import", "Not an export"))
  func notAnExportIsRefused() {
    #expect(throws: EventLogError.self) { try LibraryText.library(from: "just some words") }
  }

  private func text(titled title: String, notes: String? = nil) -> String {
    var yaml =
      "format: 2\ncontexts: []\ntags: []\nitems:\n  - id: t1\n    title: \(title)\n    context: default\n    status: open\n"
    if let notes { yaml += "    notes: \(notes)\n" }
    return yaml
  }

  @Test("a mode written in an old text is read and ignored", arguments: ["standalone", "steps", "series", "multiple"])
  func oldModeWordsAreIgnored(word: String) throws {
    let yaml = text(titled: "Plan") + "    mode: \(word)\n"

    let item = try #require(LibraryText.library(from: yaml).items.first)

    #expect(item.title == "Plan")
  }

  @Test("a start date written in an old text is read and ignored")
  func oldStartDateIsIgnored() throws {
    let yaml = text(titled: "Plan") + "    deferUntil: 2026-10-21\n"

    let item = try #require(LibraryText.library(from: yaml).items.first)

    #expect(item.title == "Plan")
  }

  @Test("an alias is refused", .scenario("text-export-import", "An alias"))
  func anAliasIsRefused() {
    let yaml =
      "format: 2\ncontexts: []\ntags: []\nitems:\n  - id: &a t1\n    title: *a\n    context: default\n    status: open\n"

    #expect(throws: EventLogError.self) { try LibraryText.library(from: yaml) }
  }

  @Test(
    "nested aliases that would grow without end are refused, quickly", .scenario("text-export-import", "Nested aliases")
  )
  func nestedAliasesAreRefused() {
    var yaml = "format: 2\ncontexts: []\ntags: []\nitems: []\nlol:\n  a: &a [x, x, x, x, x, x, x, x, x]\n"
    for (previous, name) in zip("abcdefghi", "bcdefghij") {
      yaml += "  \(name): &\(name) [\(String(repeating: "*\(previous), ", count: 8))*\(previous)]\n"
    }
    let started = ContinuousClock.now

    #expect(throws: EventLogError.self) { try LibraryText.library(from: yaml) }
    #expect(ContinuousClock.now - started < .seconds(5))
  }

  @Test("text over the size limit is refused", .scenario("text-export-import", "Text over the limit"))
  func textOverTheLimitIsRefused() {
    let valid = "format: 2\ncontexts: []\ntags: []\nitems: []\n"
    let padded = valid + String(repeating: "#", count: LibraryText.maxBytes)

    #expect(throws: EventLogError.self) { try LibraryText.library(from: padded) }
  }

  @Test(
    "a file over the size limit is refused before it is read", .scenario("text-export-import", "A file over the limit"))
  func fileOverTheLimitIsRefused() throws {
    let directory = try TemporaryDirectory()
    defer { directory.remove() }
    let url = directory.file("big.yaml")
    FileManager.default.createFile(atPath: url.path, contents: nil)
    let handle = try FileHandle(forWritingTo: url)
    try handle.truncate(atOffset: UInt64(LibraryText.maxBytes + 1))
    try handle.close()

    #expect(throws: EventLogError.self) { try LibraryText.read(contentsOf: url) }
  }

  @Test("a small file is read as it is", .scenario("text-export-import", "A small file"))
  func smallFileIsRead() throws {
    let directory = try TemporaryDirectory()
    defer { directory.remove() }
    let url = directory.file("small.yaml")
    try "format: 2\n".write(to: url, atomically: true, encoding: .utf8)

    #expect(try LibraryText.read(contentsOf: url) == "format: 2\n")
  }

  @Test("a title that is too long is refused", .scenario("text-export-import", "A long title"))
  func longTitleIsRefused() {
    let title = String(repeating: "a", count: LibraryText.maxTitleLength + 1)

    #expect(throws: EventLogError.self) { try LibraryText.library(from: text(titled: title)) }
  }

  @Test("a title at the limit is read", .scenario("text-export-import", "A title at the limit"))
  func titleAtTheLimitIsRead() throws {
    let title = String(repeating: "a", count: LibraryText.maxTitleLength)

    #expect(try LibraryText.library(from: text(titled: title)).items.first?.title == title)
  }

  @Test("notes that are too long are refused", .scenario("text-export-import", "Long notes"))
  func longNotesAreRefused() {
    let notes = String(repeating: "n", count: LibraryText.maxNotesLength + 1)

    #expect(throws: EventLogError.self) { try LibraryText.library(from: text(titled: "ok", notes: notes)) }
  }

  @Test(
    "ampersands and asterisks inside a title are text, not an alias",
    .scenario("text-export-import", "Ampersands and asterisks"))
  func ampersandsAndAsterisksAreText() throws {
    let titles = ["Q&A", "a &b and *c", "*urgent*", "&first", "5 * 3 & 2"]
    let items = titles.enumerated().map { index, title in
      ExportedItem(id: TaskID("t\(index)"), title: title, context: .default)
    }
    let export = LibraryExport(contexts: [], tags: [], items: items)

    #expect(try LibraryText.library(from: LibraryText.export(export)) == export)
  }

  @Test(
    "text nested far deeper than an export ever is, is refused without crashing",
    .scenario("text-export-import", "Deep nesting"))
  func deepNestingIsRefused() {
    let yaml = "format: 2\ncontexts: []\ntags: []\nitems: " + String(repeating: "[", count: 200_000)

    #expect(throws: EventLogError.self) { try LibraryText.library(from: yaml) }
  }
}
