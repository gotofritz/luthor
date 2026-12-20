import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

private let weekly = RepeatRule(every: 1, unit: .week)

/// A log as the app wrote it before the next occurrence became an entry.
private let oldLog = [
  captured("t1", "water plants", lamport: 1), dueSet("t1", on: "2026-10-19", lamport: 2),
  repeatSet("t1", weekly, lamport: 3),
  captured("t2", "pay rent", lamport: 4), dueSet("t2", on: "2026-11-01", lamport: 5),
  repeatSet("t2", weekly, lamport: 6),
  entrySet("n2", task: "t2", "-", done: false, on: "2026-11-01", lamport: 7),
  captured("t3", "write a book", lamport: 8),
  captured("t4", "no due date", lamport: 9), repeatSet("t4", weekly, lamport: 10),
  captured("t5", "done for good", lamport: 11), dueSet("t5", on: "2026-10-19", lamport: 12),
  repeatSet("t5", weekly, lamport: 13), dropped("t5", lamport: 14),
  projectCreated("p1", "garden", lamport: 15), dueSet("p1", on: "2026-10-19", lamport: 16),
  repeatSet("p1", weekly, lamport: 17),
]

@Suite("When the log of a task that repeats has no entry for its next occurrence")
struct NextEntryMigrationTests {
  private func configuration(in dir: TemporaryDirectory) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
  }

  private func write(_ events: [EventEnvelope], in dir: TemporaryDirectory) throws {
    try JSONLinesEventLog(fileURL: dir.file("events.jsonl")).append(events)
  }

  @Test("each open repeating task with a due date and none gets its entry, once")
  func eachGetsItsEntry() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write(oldLog, in: dir)

    let result = try NextEntryMigration.run(configuration: configuration(in: dir), stamp: "20261220")

    #expect(result.tasks == [TaskID("t1")])
    let state = LibraryState.replay(try JSONLinesEventLog(fileURL: dir.file("events.jsonl")).readAll())
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-19")])
    #expect(state.entries(of: TaskID("t1")).map(\.isDone) == [false])
    #expect(state.entries(of: TaskID("t2")).count == 1)
    #expect(state.entries(of: TaskID("t4")).isEmpty)
    #expect(state.entries(of: TaskID("p1")).isEmpty)
  }

  @Test("a second run writes nothing")
  func aSecondRunWritesNothing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write(oldLog, in: dir)
    _ = try NextEntryMigration.run(configuration: configuration(in: dir), stamp: "20261220")
    let before = try Data(contentsOf: dir.file("events.jsonl"))

    let again = try NextEntryMigration.run(configuration: configuration(in: dir), stamp: "20261221")

    #expect(again.tasks.isEmpty)
    #expect(again.backup == nil)
    #expect(try Data(contentsOf: dir.file("events.jsonl")) == before)
  }

  @Test("the log is backed up first, byte for byte, privately")
  func theLogIsBackedUpFirst() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write(oldLog, in: dir)
    let original = try Data(contentsOf: dir.file("events.jsonl"))

    let result = try NextEntryMigration.run(configuration: configuration(in: dir), stamp: "20261220")

    let backup = try #require(result.backup)
    #expect(try Data(contentsOf: backup.appendingPathComponent("events.jsonl")) == original)
    #expect(try permissions(of: backup.appendingPathComponent("events.jsonl")) == 0o600)
    #expect(try permissions(of: backup) == 0o700)
  }

  @Test("a run with nothing to add makes no backup and leaves the log alone")
  func nothingToAdd() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write([captured("t3", "write a book", lamport: 1)], in: dir)

    let result = try NextEntryMigration.run(configuration: configuration(in: dir), stamp: "20261220")

    #expect(result.tasks.isEmpty)
    #expect(result.backup == nil)
    #expect(!FileManager.default.fileExists(atPath: dir.file("backups").path))
  }

  @Test("the tool reads a log file or a shared folder from its arguments and says what it did")
  func theToolTakesArguments() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write(oldLog, in: dir)
    var lines: [String] = []

    let status = NextEntryMigration.main(
      arguments: ["--log", dir.file("events.jsonl").path], home: dir.url, stamp: "20261220"
    ) { lines.append($0) }

    #expect(status == 0)
    #expect(lines.contains { $0.contains("water plants") })
    #expect(NextEntryMigration.main(arguments: [], home: dir.url, stamp: "20261220") { _ in } == 2)
  }
}
