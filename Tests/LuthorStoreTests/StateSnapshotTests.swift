import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given a snapshot of the state a replay made")
struct StateSnapshotTests {
  private func file(_ dir: TemporaryDirectory, location: String = "mac") -> StateSnapshotFile {
    StateSnapshotFile(url: dir.file("luthor/snapshot.json"), location: location)
  }

  private func goldenSnapshot() throws -> StateSnapshot {
    let events = try GoldenLogFixture.events()
    let reading = try InMemoryReading.of(events)
    return StateSnapshot(
      state: LibraryState.replay(events), cursor: reading, last: events.max(by: EventEnvelope.replayOrder),
      lamport: events.map(\.lamport).max() ?? 0, problems: [LogProblem(file: "events-mac.jsonl", line: 3)])
  }

  @Test("saved, it comes back whole, so a start can go on from it", .scenario("state-snapshot", "Saved and loaded"))
  func savedItComesBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let snapshot = try goldenSnapshot()

    try file(dir).save(snapshot)

    #expect(try file(dir).load() == snapshot)
  }

  @Test(
    "the state it holds is the state a replay of the golden log makes, in every field",
    .scenario("state-snapshot", "The golden state survives"))
  func goldenStateSurvives() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try file(dir).save(try goldenSnapshot())

    #expect(try file(dir).load()?.state == LibraryState.replay(try GoldenLogFixture.events()))
  }

  @Test("no file is no snapshot", .scenario("state-snapshot", "No file"))
  func noFileIsNoSnapshot() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    #expect(try file(dir).load() == nil)
  }

  @Test(
    "a file that is not a snapshot is no snapshot, and saving writes over it", .scenario("state-snapshot", "Garbage"))
  func garbageIsNoSnapshot() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try FileManager.default.createDirectory(at: dir.file("luthor"), withIntermediateDirectories: true)
    try "not json".write(to: dir.file("luthor/snapshot.json"), atomically: true, encoding: .utf8)
    #expect(try file(dir).load() == nil)

    try file(dir).save(try goldenSnapshot())

    #expect(try file(dir).load() != nil)
  }

  @Test("a snapshot of another log is no snapshot of this one", .scenario("state-snapshot", "Another log"))
  func anotherLocationIsNoSnapshot() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try file(dir, location: "mac").save(try goldenSnapshot())

    #expect(try file(dir, location: "laptop").load() == nil)
  }

  @Test(
    "a snapshot is as private as the log: the file 0600, its folder 0700",
    .scenario("state-snapshot", "A private snapshot"))
  func snapshotIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    try file(dir).save(try goldenSnapshot())

    func mode(_ url: URL) throws -> Int? {
      (try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber)?.intValue
    }
    #expect(try mode(dir.file("luthor/snapshot.json")) == 0o600)
    #expect(try mode(dir.file("luthor")) == 0o700)
  }

  @Test("removing it leaves no snapshot, and removing none is fine", .scenario("state-snapshot", "Removing"))
  func removing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try file(dir).remove()
    try file(dir).save(try goldenSnapshot())

    try file(dir).remove()

    #expect(try file(dir).load() == nil)
  }

  @Test(
    "a snapshot saved by an older reducer is not trusted: the golden one must still decode to what it replays to",
    .scenario("state-snapshot", "The golden fixture"))
  func goldenSnapshotFixtureStillMatches() throws {
    if ProcessInfo.processInfo.environment["LUTHOR_WRITE_GOLDEN_SNAPSHOT"] != nil {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
      let target = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fixtures/golden-snapshot.json")
      try encoder.encode(LibraryState.replay(try GoldenLogFixture.events())).write(to: target)
    }
    guard let url = Bundle.module.url(forResource: "golden-snapshot", withExtension: "json", subdirectory: "Fixtures")
    else { throw CocoaError(.fileNoSuchFile) }
    let saved = try JSONDecoder().decode(LibraryState.self, from: Data(contentsOf: url))

    // If this fails, what a replay makes of the same events changed: regenerate Fixtures/golden-snapshot.json
    // (set LUTHOR_WRITE_GOLDEN_SNAPSHOT=1 and run this test) and raise `StateSnapshotFile.revision`.
    #expect(saved == LibraryState.replay(try GoldenLogFixture.events()))
  }
}

/// A cursor made by reading a log of `events` as the real log does.
enum InMemoryReading {
  static func of(_ events: [EventEnvelope]) throws -> LogCursor {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    try log.append(events)
    return try #require(try log.readReportingProblems().cursor)
  }
}
