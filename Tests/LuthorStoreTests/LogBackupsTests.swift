import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given the log is backed up now and then")
struct LogBackupsTests {
  private static let noon = Date(timeIntervalSince1970: 1_796_731_200)  // 2026-12-08T12:00:00Z
  private static let day: TimeInterval = 86_400

  private let events = [captured("t1", "milk", id: "e1", lamport: 1)]

  private func configuration(in dir: TemporaryDirectory) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
  }

  private func backups(in dir: TemporaryDirectory) throws -> [String] {
    guard FileManager.default.fileExists(atPath: dir.file("backups").path) else { return [] }
    return try FileManager.default.contentsOfDirectory(atPath: dir.file("backups").path).sorted()
  }

  /// Makes a backup folder as an earlier run left it, `age` seconds old.
  private func existing(_ name: String, age: TimeInterval, in dir: TemporaryDirectory) throws {
    let folder = dir.file("backups/\(name)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try "x".write(to: folder.appendingPathComponent("events.jsonl"), atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.modificationDate: Self.noon.addingTimeInterval(-age)], ofItemAtPath: folder.path)
  }

  @Test(
    "the first backup copies the log into an automatic folder named for the stamp and the device",
    .scenario("log-backups", "The first backup"))
  func theFirstBackup() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)

    let made = try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "20261208-120000")

    #expect(made?.lastPathComponent == "auto-20261208-120000@local")
    let copy = try String(
      contentsOf: dir.file("backups/auto-20261208-120000@local/events.jsonl"), encoding: .utf8)
    #expect(copy == (try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8)))
  }

  @Test("the backup and its folders are private", .scenario("log-backups", "Backups are private"))
  func theBackupIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)

    let made = try #require(try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "s"))

    #expect(try permissions(of: dir.file("backups")) == 0o700)
    #expect(try permissions(of: made) == 0o700)
    #expect(try permissions(of: made.appendingPathComponent("events.jsonl")) == 0o600)
  }

  @Test("no backup is made while the last one is less than a day old", .scenario("log-backups", "Not while recent"))
  func noBackupWhileRecent() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    try existing("auto-20261208-000000@local", age: Self.day - 60, in: dir)

    let made = try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "s")

    #expect(made == nil)
    #expect(try backups(in: dir) == ["auto-20261208-000000@local"])
  }

  @Test("a backup is made once the last one is a day old", .scenario("log-backups", "After a day"))
  func aBackupAfterADay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    try existing("auto-20261207-120000@local", age: Self.day, in: dir)

    let made = try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "20261208-120000")

    #expect(made != nil)
    #expect(try backups(in: dir).count == 2)
  }

  @Test(
    "another device's backup, or a compaction's, does not count as this device's last one",
    .scenario("log-backups", "Only this device's backups count"))
  func onlyThisDevicesAutomaticBackupsCount() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    try existing("auto-20261208-110000@phone", age: 60, in: dir)
    try existing("compact-20261208-110000", age: 60, in: dir)

    #expect(try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "s") != nil)
  }

  @Test("nothing is backed up before there is a log", .scenario("log-backups", "Nothing to back up"))
  func nothingToBackUp() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    let made = try LogBackups.backUpIfDue(configuration: configuration(in: dir), now: Self.noon, stamp: "s")

    #expect(made == nil)
    #expect(try backups(in: dir).isEmpty)
  }

  @Test(
    "in a shared folder every device's file is in the backup, named for this device",
    .scenario("log-backups", "A shared folder backup"))
  func aSharedFolderBackup() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    try config.makeEventLog().append(events)
    try DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("phone"))
      .append([captured("t2", "call mum", id: "p1", device: "phone", lamport: 1)])

    let made = try #require(try LogBackups.backUpIfDue(configuration: config, now: Self.noon, stamp: "s"))

    #expect(made.lastPathComponent == "auto-s@mac")
    let kept = try FileManager.default.contentsOfDirectory(atPath: made.path).sorted()
    #expect(kept == ["events-mac.jsonl", "events-phone.jsonl"])
  }

  @Test("pruning keeps the newest 14 automatic backups of this device", .scenario("log-backups", "Automatic backups"))
  func pruningAutomaticBackups() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    for number in 1...20 {
      try existing(String(format: "auto-202611%02d-120000@local", number), age: 0, in: dir)
    }

    let removed = try LogBackups.prune(configuration: config)

    #expect(removed == 6)
    let left = try backups(in: dir)
    #expect(left.count == 14)
    #expect(left.first == "auto-20261107-120000@local" && left.last == "auto-20261120-120000@local")
  }

  @Test(
    "pruning keeps the newest 5 compaction backups, and leaves other devices' backups alone",
    .scenario("log-backups", "Compaction backups"))
  func pruningCompactionBackups() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    for number in 1...8 { try existing("compact-2026110\(number)-120000", age: 0, in: dir) }
    try existing("auto-20260101-120000@phone", age: 0, in: dir)
    try existing("something-else", age: 0, in: dir)

    let removed = try LogBackups.prune(configuration: config)

    #expect(removed == 3)
    let left = try backups(in: dir)
    #expect(left.filter { $0.hasPrefix("compact-") }.count == 5)
    #expect(left.contains("compact-20261108-120000") && !left.contains("compact-20261103-120000"))
    #expect(left.contains("auto-20260101-120000@phone") && left.contains("something-else"))
  }

  @Test("a backup that was just made is never the one pruned", .scenario("log-backups", "The newest survives"))
  func theNewestSurvives() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    for number in 1...14 {
      try existing(String(format: "auto-202611%02d-120000@local", number), age: Self.day * 2, in: dir)
    }

    try LogBackups.maintain(configuration: config, now: Self.noon, stamp: "20261208-120000")

    let left = try backups(in: dir)
    #expect(left.count == 14)
    #expect(left.contains("auto-20261208-120000@local") && !left.contains("auto-20261101-120000@local"))
  }

  @Test("maintenance makes private what an older build left readable by others", .scenario("log-backups", "Tightening"))
  func maintenanceTightensWhatIsThere() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    try setPermissions(0o644, of: dir.file("events.jsonl"))
    try existing("compact-20261101-120000", age: 0, in: dir)
    try setPermissions(0o755, of: dir.file("backups"))
    try setPermissions(0o755, of: dir.file("backups/compact-20261101-120000"))
    try setPermissions(0o644, of: dir.file("backups/compact-20261101-120000/events.jsonl"))

    try LogBackups.maintain(configuration: config, now: Self.noon, stamp: "s")

    #expect(try permissions(of: dir.file("events.jsonl")) == 0o600)
    #expect(try permissions(of: dir.file("backups")) == 0o700)
    #expect(try permissions(of: dir.file("backups/compact-20261101-120000")) == 0o700)
    #expect(try permissions(of: dir.file("backups/compact-20261101-120000/events.jsonl")) == 0o600)
  }

  @Test("a failure is recorded in the diagnostics log and thrown", .scenario("log-backups", "A failure"))
  func aFailureIsRecorded() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    try "in the way".write(to: dir.file("backups"), atomically: true, encoding: .utf8)
    let diagnostics = DiagnosticsLog(fileURL: dir.file("diagnostics.log"), clock: { Self.noon })

    #expect(throws: EventLogError.self) {
      try LogBackups.maintain(configuration: config, now: Self.noon, stamp: "s", diagnostics: diagnostics)
    }

    let text = try String(contentsOf: dir.file("diagnostics.log"), encoding: .utf8)
    #expect(text.contains("backup failed"))
  }

  @Test(
    "while Developer mode is on, a start with no backup due says why none was made",
    .scenario("log-backups", "A skipped backup explained"))
  func aSkippedBackupIsExplained() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(in: dir)
    try config.makeEventLog().append(events)
    let diagnostics = DiagnosticsLog(fileURL: dir.file("diagnostics.log"), clock: { Self.noon }, verbose: { true })

    try LogBackups.maintain(configuration: config, now: Self.noon, stamp: "a", diagnostics: diagnostics)
    try LogBackups.maintain(configuration: config, now: Self.noon, stamp: "b", diagnostics: diagnostics)

    let text = try String(contentsOf: dir.file("diagnostics.log"), encoding: .utf8)
    #expect(text.components(separatedBy: "backup made").count == 2)
    #expect(text.contains("debug: no backup due: the last one is less than a day old, 1 kept"))
  }
}
