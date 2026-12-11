import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// The one-off move from copies to series, steps and blocks, run from Settings on a log written the old way:
// the log is backed up first, the finished copies become the history of one series, a relaunch shows the same,
// and running it again does nothing.

@MainActor
@Suite("Given a log the old model wrote, with finished copies of a repeating task and of a split task")
struct MigrationFlowTests {
  private let oldLog = [
    captured("t1", "water the plants", lamport: 1), repeatSet("t1", RepeatRule(every: 1, unit: .week), lamport: 2),
    completed("t1", on: "2026-10-05", lamport: 3), recurred("t1", as: "t2", due: "2026-10-12", lamport: 4),
    completed("t2", on: "2026-10-12", lamport: 5), recurred("t2", as: "t3", due: "2026-10-19", lamport: 6),
    captured("s1", "write report", lamport: 7), captured("s2", "write report", lamport: 8),
    splitOff("s2", from: "s1", lamport: 9), completed("s2", on: "2026-10-13", lamport: 10),
    dayBlockSet("lunch", "Lunch", 720, 780, on: "2026-10-19", lamport: 11),
  ]

  @Test("migrating backs up the log, leaves one series and one steps task, and keeps the lunch on the calendar")
  func migrating() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let configuration = LuthorConfiguration(environment: ["LUTHOR_LOG": url.path], home: dir.url)
    try configuration.makeEventLog().append(oldLog)
    let before = try Data(contentsOf: url)
    let library = launchApp(on: url)
    library.onBackUpBeforeMigration = {
      try LogBackups.backUpBeforeMigration(configuration: configuration, stamp: "20261211-010000").path
    }

    library.migrateOldData()

    let backup = dir.file("backups/migrate-20261211-010000/events.jsonl")
    #expect(try Data(contentsOf: backup) == before)
    let relaunched = launchApp(on: url)
    #expect(Set(relaunched.tasks.map(\.title)) == ["water the plants", "write report"])
    #expect(relaunched.mode(of: TaskID("t3")) == .series)
    #expect(relaunched.entries(of: TaskID("t3")).compactMap(\.date) == [date("2026-10-05"), date("2026-10-12")])
    #expect(relaunched.mode(of: TaskID("s1")) == .steps)
    #expect(relaunched.entries(of: TaskID("s1")).map(\.isDone) == [false, true])
    relaunched.show(.today)
    relaunched.showDay(date("2026-10-19"))
    #expect(relaunched.planBlocks.map(\.title) == ["Lunch"])
  }

  @Test("running it again does nothing")
  func runningItAgain() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    try JSONLinesEventLog(fileURL: url).append(oldLog)
    let library = launchApp(on: url)
    library.migrateOldData()
    let size = try Data(contentsOf: url).count

    library.migrateOldData()

    #expect(try Data(contentsOf: url).count == size)
    #expect(library.migrationMessage == "Nothing to migrate.")
  }
}
