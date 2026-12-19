import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given the log holds the whole task history")
struct PrivatePermissionsTests {
  private let events = [
    captured("t1", "milk", id: "e1", lamport: 1),
    renamed("t1", to: "oat milk", id: "e2", lamport: 2),
  ]

  private func configuration(logAt file: URL) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": file.path], home: file.deletingLastPathComponent())
  }

  @Test("a new log is a private file in a private directory", .scenario("log-backups", "A new log"))
  func aNewLogIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("luthor/events.jsonl")

    try JSONLinesEventLog(fileURL: file).append(events)

    #expect(try permissions(of: file) == 0o600)
    #expect(try permissions(of: file.deletingLastPathComponent()) == 0o700)
  }

  @Test(
    "a device file in a new shared folder is private, and so is the folder", .scenario("log-backups", "A device file"))
  func aDeviceFileIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let folder = dir.file("Dropbox/Luthor")

    try DeviceFilesEventLog(directory: folder, deviceID: DeviceID("mac")).append(events)

    #expect(try permissions(of: folder.appendingPathComponent("events-mac.jsonl")) == 0o600)
    #expect(try permissions(of: folder) == 0o700)
  }

  @Test(
    "Repair Log leaves the log and its rejected lines private", .scenario("log-backups", "Repair keeps things private"))
  func repairKeepsThingsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("events.jsonl")
    let log = JSONLinesEventLog(fileURL: file)
    try log.append(events)
    try Self.append("garbage\n", to: file)

    #expect(try log.quarantineUnreadableLines() == 1)

    #expect(try permissions(of: file) == 0o600)
    #expect(try permissions(of: file.appendingPathExtension("rejected")) == 0o600)
  }

  @Test(
    "a compaction leaves the log private, and the backups with it", .scenario("log-backups", "A compaction is private"))
  func compactionIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let file = dir.file("events.jsonl")
    let config = configuration(logAt: file)
    try config.makeEventLog().append(events)
    try setPermissions(0o644, of: file)

    let result = try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    #expect(try permissions(of: file) == 0o600)
    #expect(try permissions(of: result.backupFolder.deletingLastPathComponent()) == 0o700)
    #expect(try permissions(of: result.backupFolder) == 0o700)
    #expect(try permissions(of: result.backupFolder.appendingPathComponent("events.jsonl")) == 0o600)
    #expect(try permissions(of: result.backupFolder.appendingPathComponent("library.yml")) == 0o600)
  }

  @Test("a compaction leaves the files it sets aside private", .scenario("log-backups", "Set-aside files"))
  func setAsideFilesArePrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let phone = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("phone"))
    try phone.append([captured("t2", "call mum", id: "p1", device: "phone", lamport: 1)])
    try config.makeEventLog().append(events)

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    #expect(try permissions(of: dir.file("events-mac.jsonl")) == 0o600)
    #expect(try permissions(of: dir.file("events-phone.jsonl.compacted-s")) == 0o600)
  }

  @Test("the files of the compaction handshake are private", .scenario("log-backups", "Handshake files"))
  func handshakeFilesArePrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let handshake = CompactionHandshake(directory: dir.file("shared"), deviceID: DeviceID("mac"))

    _ = try handshake.request(id: "20261208T100000Z", at: "2026-12-08T10:00:00Z")

    let names = try FileManager.default.contentsOfDirectory(atPath: dir.file("shared").path)
    #expect(!names.isEmpty)
    for name in names {
      #expect(try permissions(of: dir.file("shared/\(name)")) == 0o600)
    }
  }

  @Test("the log copied into a Dropbox folder is private", .scenario("log-backups", "The copied log"))
  func theCopiedLogIsPrivate() throws {
    let home = try TemporaryDirectory()
    defer { home.remove() }
    let homeLog = home.file(".luthor/events.jsonl")
    try JSONLinesEventLog(fileURL: homeLog).append(events)
    try setPermissions(0o644, of: homeLog)
    let storage = LogStorage(kind: .dropbox, dropboxFolder: home.file("Dropbox/Luthor"))

    try storage.prepare(home: home.url, deviceID: DeviceID("desk"))

    #expect(try permissions(of: storage.dropboxFolder.appendingPathComponent("events-desk.jsonl")) == 0o600)
  }

  private static func append(_ text: String, to file: URL) throws {
    let handle = try FileHandle(forWritingTo: file)
    defer { try? handle.close() }
    try handle.seekToEnd()
    try handle.write(contentsOf: Data(text.utf8))
  }
}
