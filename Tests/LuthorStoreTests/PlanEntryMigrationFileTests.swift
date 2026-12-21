import Foundation
import LuthorDomain
import LuthorTestSupport
import Testing

@testable import LuthorStore

private let oldLog = [
  captured("t1", "write report", lamport: 1), scheduled("t1", on: "2026-10-19", lamport: 2),
  captured("t2", "idea", lamport: 3),
]

private func write(_ events: [EventEnvelope], to url: URL) throws {
  try JSONLinesEventLog(fileURL: url).append(events)
}

@Suite("When the plan entries are added to a log on disk")
struct PlanEntryMigrationFileTests {
  @Test("a check lists the tasks and writes nothing")
  func checkWritesNothing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("events.jsonl")
    try write(oldLog, to: file)
    let before = try Data(contentsOf: file)

    let outcome = try PlanEntryMigration.run(at: file, deviceID: DeviceID("mac"), apply: false)

    #expect(outcome.tasks == ["write report"])
    #expect(try Data(contentsOf: file) == before)
    #expect(outcome.backups.isEmpty)
  }

  @Test("it backs the file up first, then appends the entries, and a second run writes nothing")
  func backsUpAndAppends() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("events.jsonl")
    try write(oldLog, to: file)
    let before = try Data(contentsOf: file)

    let outcome = try PlanEntryMigration.run(at: file, deviceID: DeviceID("mac"), apply: true)

    let backup = dir.file("events.jsonl.pre-plan-entries")
    #expect(outcome.backups == [backup])
    #expect(try Data(contentsOf: backup) == before)
    var attributes = stat()
    #expect(stat(backup.path, &attributes) == 0 && attributes.st_mode & 0o777 == 0o600)
    let state = LibraryState.replay(try JSONLinesEventLog(fileURL: file).readAll())
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-19")])
    let after = try Data(contentsOf: file)
    #expect(after.starts(with: before))

    let again = try PlanEntryMigration.run(at: file, deviceID: DeviceID("mac"), apply: true)
    #expect(again.tasks.isEmpty)
    #expect(try Data(contentsOf: file) == after)
  }

  @Test("it refuses to overwrite an earlier backup and changes nothing")
  func refusesAnEarlierBackup() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("events.jsonl")
    try write(oldLog, to: file)
    try Data("old".utf8).write(to: dir.file("events.jsonl.pre-plan-entries"))
    let before = try Data(contentsOf: file)

    #expect(throws: PlanEntryMigration.Failure.self) {
      try PlanEntryMigration.run(at: file, deviceID: DeviceID("mac"), apply: true)
    }
    #expect(try Data(contentsOf: file) == before)
  }

  @Test("in a shared folder it appends to this device's own file and backs up the files there were")
  func sharedFolder() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let others = [
      captured("t1", "write report", device: "other", lamport: 1),
      scheduled("t1", on: "2026-10-19", device: "other", lamport: 2),
    ]
    try write(others, to: dir.file("events-other.jsonl"))

    let outcome = try PlanEntryMigration.run(at: dir.url, deviceID: DeviceID("mac"), apply: true)

    #expect(outcome.tasks == ["write report"])
    #expect(outcome.backups == [dir.file("events-other.jsonl.pre-plan-entries")])
    let own = try JSONLinesEventLog(fileURL: dir.file("events-mac.jsonl")).readAll()
    #expect(own.map(\.deviceID) == [DeviceID("mac")])
    let state = LibraryState.replay(try DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("mac")).readAll())
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-19")])
  }
}
