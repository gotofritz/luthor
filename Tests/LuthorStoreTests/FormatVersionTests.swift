import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given the log folder carries the format version of the build that wrote it")
struct FormatVersionTests {
  private let first = captured("t1", "buy milk", id: "e1", lamport: 1)
  private let second = captured("t2", "pay rent", id: "e2", lamport: 2)

  private func marker(in folder: URL) -> URL {
    folder.appendingPathComponent(LogFormat.markerFileName)
  }

  @Test("a build writing a log with no marker leaves its own version in the folder")
  func writingLeavesTheMarker() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    try JSONLinesEventLog(fileURL: dir.file("luthor/events.jsonl")).append([first])

    let text = try String(contentsOf: marker(in: dir.file("luthor")), encoding: .utf8)
    #expect(text == "\(LogFormat.current)\n")
  }

  @Test("the marker is a private file, like the log")
  func theMarkerIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    try JSONLinesEventLog(fileURL: dir.file("luthor/events.jsonl")).append([first])

    let attributes = try FileManager.default.attributesOfItem(atPath: marker(in: dir.file("luthor")).path)
    #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
  }

  @Test("a log marked by a newer build refuses an append and stays as it was")
  func aNewerLogRefusesAppends() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    try log.append([first])
    let newer = LogFormat.current + 1
    try "\(newer)\n".write(to: marker(in: dir.url), atomically: true, encoding: .utf8)
    let before = try Data(contentsOf: dir.file("events.jsonl"))

    #expect(throws: EventLogError.newerFormat(found: newer, supported: LogFormat.current)) {
      try log.append([second])
    }

    #expect(try Data(contentsOf: dir.file("events.jsonl")) == before)
    #expect(try String(contentsOf: marker(in: dir.url), encoding: .utf8) == "\(newer)\n")
  }

  @Test("a log marked by a newer build can still be read")
  func aNewerLogCanBeRead() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    try log.append([first])
    try "\(LogFormat.current + 1)\n".write(to: marker(in: dir.url), atomically: true, encoding: .utf8)

    #expect(try log.readAll() == [first])
  }

  @Test("a shared folder marked by a newer build refuses this device's append")
  func aNewerSharedFolderRefusesAppends() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("mac"))
    try "\(LogFormat.current + 1)\n".write(to: marker(in: dir.url), atomically: true, encoding: .utf8)

    #expect(throws: EventLogError.newerFormat(found: LogFormat.current + 1, supported: LogFormat.current)) {
      try log.append([first])
    }

    #expect(!FileManager.default.fileExists(atPath: dir.file("events-mac.jsonl").path))
  }

  @Test("a marker that is not a version number refuses an append and stays as it was")
  func anUnreadableMarkerRefusesAppends() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    try "soon\n".write(to: marker(in: dir.url), atomically: true, encoding: .utf8)

    #expect(throws: EventLogError.self) { try log.append([first]) }

    #expect(!FileManager.default.fileExists(atPath: dir.file("events.jsonl").path))
    #expect(try String(contentsOf: marker(in: dir.url), encoding: .utf8) == "soon\n")
  }

  @Test("a marker of this build's version lets appends through")
  func theSameVersionAppends() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))
    try "\(LogFormat.current)\n".write(to: marker(in: dir.url), atomically: true, encoding: .utf8)

    try log.append([first, second])

    #expect(try log.readAll() == [first, second])
  }

  @Test("the refusal says the log is from a newer build and what to do")
  func theRefusalHasWords() {
    let text = LogFormat.describe(found: 3, supported: 1)

    #expect(text.contains("newer"))
    #expect(text.contains("3"))
    #expect(text.contains("1"))
    #expect(text.contains("Update"))
  }
}
