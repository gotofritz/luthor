import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("Given a device whose log file reaches the segment size")
struct LogSegmentTests {
  private func log(_ dir: TemporaryDirectory, device: String = "mac", segmentBytes: Int = 1) -> DeviceFilesEventLog {
    DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID(device), segmentBytes: segmentBytes)
  }

  private func names(_ dir: TemporaryDirectory) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: dir.url.path).sorted()
  }

  private func event(_ number: Int, device: String = "mac") -> EventEnvelope {
    captured("t\(number)", "task \(number)", id: "e\(device)\(number)", device: device, lamport: UInt64(number))
  }

  @Test(
    "the next append seals the file as segment 1 and writes to a fresh one",
    .scenario("log-segments", "A file is sealed"))
  func appendSealsTheFile() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)

    try mac.append([event(1)])
    try mac.append([event(2)])

    #expect(try names(dir) == ["events-mac+000001.jsonl", "events-mac.jsonl"])
    #expect(try JSONLinesEventLog(fileURL: dir.file("events-mac+000001.jsonl")).readAll() == [event(1)])
    #expect(try JSONLinesEventLog(fileURL: dir.file("events-mac.jsonl")).readAll() == [event(2)])
  }

  @Test("below the size nothing is sealed", .scenario("log-segments", "Below the size"))
  func belowTheSizeNothingIsSealed() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir, segmentBytes: 1_000_000)

    for number in 1...5 { try mac.append([event(number)]) }

    #expect(try names(dir) == ["events-mac.jsonl"])
  }

  @Test("segments are numbered in the order they were sealed", .scenario("log-segments", "Numbered in order"))
  func segmentsAreNumberedInOrder() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)

    for number in 1...4 { try mac.append([event(number)]) }

    #expect(
      try names(dir) == [
        "events-mac+000001.jsonl", "events-mac+000002.jsonl", "events-mac+000003.jsonl", "events-mac.jsonl",
      ])
  }

  @Test(
    "a sealed segment keeps its bytes while later events are appended",
    .scenario("log-segments", "A segment keeps its bytes"))
  func sealedSegmentKeepsItsBytes() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)
    try mac.append([event(1)])
    try mac.append([event(2)])
    let sealed = try Data(contentsOf: dir.file("events-mac+000001.jsonl"))

    try mac.append([event(3)])
    try mac.append([event(4)])

    #expect(try Data(contentsOf: dir.file("events-mac+000001.jsonl")) == sealed)
  }

  @Test("reading gives every event across the segments and the open file", .scenario("log-segments", "Across segments"))
  func readingSpansSegments() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)

    for number in 1...5 { try mac.append([event(number)]) }

    #expect(try mac.readAll() == (1...5).map { event($0) })
  }

  @Test("a file bigger than the size becomes one segment, nothing is cut", .scenario("log-segments", "A big file"))
  func bigFileBecomesOneSegment() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let big = log(dir, segmentBytes: 1_000_000)
    try big.append((1...5).map { event($0) })

    try log(dir, segmentBytes: 10).append([event(6)])

    #expect(try names(dir) == ["events-mac+000001.jsonl", "events-mac.jsonl"])
    #expect(try big.readAll() == (1...6).map { event($0) })
  }

  @Test("another device's segments are read too", .scenario("log-segments", "Another device's segments"))
  func anotherDevicesSegmentsAreRead() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let air = log(dir, device: "air")
    for number in 1...3 { try air.append([event(number, device: "air")]) }

    #expect(try log(dir, device: "mac").readAll() == (1...3).map { event($0, device: "air") })
  }

  @Test("a segment may only hold the events of its own device", .scenario("log-segments", "A foreign device"))
  func segmentRefusesAForeignDevice() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try JSONLinesEventLog(fileURL: dir.file("events-mac+000001.jsonl")).append([event(1, device: "air")])

    let reading = try log(dir).readReportingProblems()

    #expect(reading.events.isEmpty)
    #expect(reading.problems == [LogProblem(file: "events-mac+000001.jsonl", line: 1)])
  }

  @Test(
    "the half-synced last line of another device's segment is skipped, but not of its own",
    .scenario("log-segments", "A half-synced tail"))
  func halfSyncedTailOfASegment() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let text = try EventLine.encode(event(1, device: "air")) + "\n" + #"{"data":{"taskID":"t2","ti"#
    try text.write(to: dir.file("events-air+000001.jsonl"), atomically: true, encoding: .utf8)

    #expect(try log(dir, device: "mac").readAll() == [event(1, device: "air")])
    #expect(throws: EventLogError.unreadableLine(2)) { try log(dir, device: "air").readAll() }
  }

  @Test(
    "after a rotation an incremental read gives only what was appended, found in the segment the file became",
    .scenario("log-segments", "After a rotation"))
  func rotationKeepsTheReaderGoing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)
    try mac.append([event(1)])
    let cursor = try #require(try mac.readReportingProblems().cursor)

    try mac.append([event(2)])

    #expect(try mac.readIncrement(since: cursor)?.events == [event(2)])
  }

  @Test(
    "after several rotations an incremental read still gives each event once, in the files they are in",
    .scenario("log-segments", "After several rotations"))
  func severalRotationsKeepTheReaderGoing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)
    try mac.append([event(1)])
    let cursor = try #require(try mac.readReportingProblems().cursor)

    for number in 2...5 { try mac.append([event(number)]) }

    let reading = try #require(try mac.readIncrement(since: cursor))
    #expect(reading.events == (2...5).map { event($0) })
    // And from the cursor that reading gives, nothing is new.
    let next = try #require(reading.cursor)
    #expect(try mac.readIncrement(since: next)?.events == [])
  }

  @Test(
    "an open file that was replaced by something else, not sealed, still sends the reader back to the start",
    .scenario("log-segments", "A replaced file"))
  func replacedFileStillGivesUp() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir, segmentBytes: 1_000_000)
    try mac.append([event(1), event(2)])
    let cursor = try #require(try mac.readReportingProblems().cursor)

    try FileManager.default.removeItem(at: dir.file("events-mac.jsonl"))
    try mac.append([event(3)])

    #expect(try mac.readIncrement(since: cursor) == nil)
  }

  @Test(
    "an incremental read of the open file still works while no rotation happens",
    .scenario("log-segments", "No rotation"))
  func incrementalReadWithoutRotation() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir, segmentBytes: 1_000_000)
    try mac.append([event(1)])
    let cursor = try #require(try mac.readReportingProblems().cursor)

    try mac.append([event(2)])

    #expect(try mac.readIncrement(since: cursor)?.events == [event(2)])
  }

  @Test("a sealed segment is as private as the file it was", .scenario("log-segments", "A private segment"))
  func sealedSegmentIsPrivate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let mac = log(dir)
    try mac.append([event(1)])
    try mac.append([event(2)])

    let mode =
      try FileManager.default.attributesOfItem(atPath: dir.file("events-mac+000001.jsonl").path)[
        .posixPermissions] as? NSNumber
    #expect(mode?.intValue == 0o600)
  }

  @Test(
    "a device name can never be mistaken for a segment: the sign that marks one is not allowed in a name",
    .scenario("log-segments", "Names never look like segments"))
  func deviceNamesNeverLookLikeSegments() {
    #expect(DeviceFilesEventLog.fileName(for: DeviceID("mac+000001")) == "events-mac-000001.jsonl")
    #expect(DeviceFilesEventLog.isSegment(named: "events-mac+000001.jsonl"))
    #expect(!DeviceFilesEventLog.isSegment(named: "events-mac.jsonl"))
    #expect(!DeviceFilesEventLog.isSegment(named: "events-mac-000001.jsonl"))
    #expect(!DeviceFilesEventLog.isSegment(named: "events-mac+000001.jsonl.compacted-s"))
  }

  @Test(
    "Repair Log also moves a damaged line out of this device's sealed segment",
    .scenario("log-segments", "Repair reaches segments"))
  func repairReachesOwnSegments() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let good = try EventLine.encode(event(1))
    try (good + "\ngarbage\n").write(to: dir.file("events-mac+000001.jsonl"), atomically: true, encoding: .utf8)

    #expect(try log(dir).quarantineUnreadableLines() == 1)
    #expect(try log(dir).readAll() == [event(1)])
  }

  @Test(
    "Compact Log folds the segments into one file and sets the old ones aside",
    .scenario("log-segments", "Compacting folds segments"))
  func compactingFoldsSegments() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let mac = log(dir)
    for number in 1...4 { try mac.append([event(number)]) }

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let live = try names(dir).filter(DeviceFilesEventLog.isDeviceLog(named:))
    #expect(live == ["events-mac.jsonl"])
    #expect(try names(dir).contains("events-mac+000001.jsonl.compacted-s"))
    #expect(LibraryState.replay(try mac.readAll()).export().items.count == 4)
  }
}
