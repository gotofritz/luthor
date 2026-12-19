import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given a diagnostics log for failures")
struct DiagnosticsLogTests {
  private static let noon = Date(timeIntervalSince1970: 1_796_731_200)  // 2026-12-08T12:00:00Z

  private func log(in dir: TemporaryDirectory, maxBytes: Int = 1_000_000) -> DiagnosticsLog {
    DiagnosticsLog(fileURL: dir.file("logs/diagnostics.log"), maxBytes: maxBytes, clock: { Self.noon })
  }

  @Test("a message is written as a line that starts with the time", .scenario("diagnostics", "A message is a line"))
  func aMessageIsALine() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    log(in: dir).record("backup failed: disk full")

    let text = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    #expect(text == "2026-12-08T12:00:00Z backup failed: disk full\n")
  }

  @Test(
    "messages follow each other, and a message of several lines stays one line",
    .scenario("diagnostics", "Messages follow"))
  func messagesFollow() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let diagnostics = log(in: dir)

    diagnostics.record("first")
    diagnostics.record("second\nline")

    let text = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    #expect(text.split(separator: "\n").count == 2)
    #expect(text.hasSuffix("second line\n"))
  }

  @Test("the file and its folder are private", .scenario("diagnostics", "Private"))
  func itIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    log(in: dir).record("hello")

    #expect(try permissions(of: dir.file("logs/diagnostics.log")) == 0o600)
    #expect(try permissions(of: dir.file("logs")) == 0o700)
  }

  @Test(
    "a file past its limit is set aside as .1, replacing the older one, and a new one starts",
    .scenario("diagnostics", "Rotating"))
  func itRotates() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let diagnostics = log(in: dir, maxBytes: 100)

    for number in 1...6 { diagnostics.record("message number \(number) with some padding") }

    let current = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    let older = try String(contentsOf: dir.file("logs/diagnostics.log.1"), encoding: .utf8)
    #expect(current.contains("message number 6"))
    #expect(older.contains("message number 5") || older.contains("message number 4"))
    #expect(!FileManager.default.fileExists(atPath: dir.file("logs/diagnostics.log.2").path))
    #expect(try permissions(of: dir.file("logs/diagnostics.log.1")) == 0o600)
  }

  @Test(
    "a folder that cannot be written does not stop the app: nothing is recorded",
    .scenario("diagnostics", "A failure to record"))
  func aFailureToRecordIsNotFatal() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try "in the way".write(to: dir.file("logs"), atomically: true, encoding: .utf8)

    log(in: dir).record("hello")

    #expect(try String(contentsOf: dir.file("logs"), encoding: .utf8) == "in the way")
  }

  @Test(
    "the configuration puts it next to the default log, whatever the log's place", .scenario("diagnostics", "Its place")
  )
  func theConfigurationPlacesIt() throws {
    let home = URL(fileURLWithPath: "/Users/me")
    let shared = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": "/Users/me/Dropbox/Luthor", "LUTHOR_DEVICE_ID": "mac"], home: home)

    #expect(shared.diagnosticsURL.path == "/Users/me/.luthor/diagnostics.log")
  }

  @Test("a failed compaction is recorded", .scenario("diagnostics", "A failed compaction"))
  func aFailedCompactionIsRecorded() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try "garbage\n".write(to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)
    let config = LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)

    #expect(throws: EventLogError.self) {
      try LogCompactor.compact(
        configuration: config, ids: SequentialIDs(), stamp: "s", diagnostics: log(in: dir))
    }

    let text = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    #expect(text.contains("compaction failed"))
  }

  @Test(
    "a compaction that worked is recorded with the backup folder", .scenario("diagnostics", "A compaction that worked"))
  func aCompactionIsRecorded() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    try config.makeEventLog().append([captured("t1", "milk", id: "e1", lamport: 1)])

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s", diagnostics: log(in: dir))

    let text = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    #expect(text.contains("compacted") && text.contains("compact-s"))
  }

  @Test(
    "a debug line is not written while Developer mode is off, and its text is not even built",
    .scenario("diagnostics", "Off"))
  func aDebugLineNeedsDeveloperMode() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let diagnostics = log(in: dir)
    var built = false

    diagnostics.debug {
      built = true
      return "reload took 12 ms"
    }

    #expect(!built)
    #expect(!FileManager.default.fileExists(atPath: dir.file("logs/diagnostics.log").path))
  }

  @Test("a debug line is written as a line marked debug while Developer mode is on", .scenario("diagnostics", "Marked"))
  func aDebugLineIsMarked() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let diagnostics = DiagnosticsLog(
      fileURL: dir.file("logs/diagnostics.log"), clock: { Self.noon }, verbose: { true })

    diagnostics.record("backup failed: disk full")
    diagnostics.debug { "reload took 12 ms" }

    let text = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    #expect(text == "2026-12-08T12:00:00Z backup failed: disk full\n2026-12-08T12:00:00Z debug: reload took 12 ms\n")
  }

  @Test(
    "while Developer mode is on the file may grow to the larger limit before it is set aside",
    .scenario("diagnostics", "A larger limit"))
  func theLimitIsLargerWhileOn() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let diagnostics = DiagnosticsLog(
      fileURL: dir.file("logs/diagnostics.log"), maxBytes: 100, verboseMaxBytes: 100_000, clock: { Self.noon },
      verbose: { true })

    for number in 1...6 { diagnostics.record("message number \(number) with some padding") }

    #expect(!FileManager.default.fileExists(atPath: dir.file("logs/diagnostics.log.1").path))
  }

  @Test(
    "a compaction that worked writes its steps while Developer mode is on, and only the result otherwise",
    .scenario("diagnostics", "Step by step"))
  func aCompactionIsDescribedStepByStep() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    try config.makeEventLog().append([captured("t1", "secret milk", id: "e1", lamport: 1)])
    let quiet = log(in: dir)
    let loud = DiagnosticsLog(fileURL: dir.file("logs/loud.log"), clock: { Self.noon }, verbose: { true })

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "a", diagnostics: quiet)
    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "b", diagnostics: loud)

    let quietText = try String(contentsOf: dir.file("logs/diagnostics.log"), encoding: .utf8)
    let loudText = try String(contentsOf: dir.file("logs/loud.log"), encoding: .utf8)
    #expect(quietText.split(separator: "\n").count == 1)
    #expect(loudText.contains("debug: compaction started: 1 events in 1 files"))
    #expect(loudText.contains("debug: compaction check passed: library"))
    #expect(loudText.contains("debug: compaction check passed: plan and review"))
    #expect(loudText.contains("debug: compaction swapped in 1 events"))
    #expect(!loudText.contains("milk"))
  }
}
