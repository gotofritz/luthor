import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

/// A log that counts how it is read: whole, or only what was appended.
final class CountingLog: EventLog, @unchecked Sendable {
  private let base: any EventLog
  private let lock = NSLock()
  private var wholeReads = 0

  init(_ base: any EventLog) { self.base = base }

  var wholeReadCount: Int { lock.withLock { wholeReads } }

  func readAll() throws(EventLogError) -> [EventEnvelope] {
    lock.withLock { wholeReads += 1 }
    return try base.readAll()
  }

  func readReportingProblems() throws(EventLogError) -> LogReading {
    lock.withLock { wholeReads += 1 }
    return try base.readReportingProblems()
  }

  func append(_ events: [EventEnvelope]) throws(EventLogError) { try base.append(events) }
  func quarantineUnreadableLines() throws(EventLogError) -> Int { try base.quarantineUnreadableLines() }
  func changeToken() -> String? { base.changeToken() }
  func readIncrement(since cursor: LogCursor) throws(EventLogError) -> LogReading? {
    try base.readIncrement(since: cursor)
  }
}

@MainActor
@Suite("Given a Mac that saves the state it replayed every ten events")
struct StateSnapshotFlowTests {
  private func snapshotFile(_ dir: TemporaryDirectory) -> StateSnapshotFile {
    StateSnapshotFile(url: dir.file("home/.luthor/state-snapshot.json"), location: "dropbox|desk", interval: 10)
  }

  private func open(_ folder: TemporaryDirectory, snapshots: StateSnapshotFile) -> (LibraryViewModel, CountingLog) {
    let log = CountingLog(DeviceFilesEventLog(directory: folder.url, deviceID: DeviceID("desk")))
    return (launchApp(log: log, device: "desk", snapshots: snapshots), log)
  }

  private func titles(_ library: LibraryViewModel) -> Set<String> { Set(library.tasks.map(\.title)) }

  @Test(
    "the next start goes on from the snapshot and reads only what was written since",
    .scenario("state-snapshot", "Only what is new"))
  func nextStartReadsOnlyWhatIsNew() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    for number in 1...30 { desk.capture("task \(number)") }
    let (first, firstLog) = open(dropbox, snapshots: snapshotFile(home))
    #expect(firstLog.wholeReadCount == 1)
    #expect(titles(first).count == 30)
    desk.capture("written after the snapshot")

    let (second, secondLog) = open(dropbox, snapshots: snapshotFile(home))

    #expect(secondLog.wholeReadCount == 0)
    #expect(titles(second) == Set((1...30).map { "task \($0)" } + ["written after the snapshot"]))
  }

  @Test("it goes on across a rotation of the file that was read", .scenario("state-snapshot", "Across a rotation"))
  func goesOnAcrossARotation() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: 1_500)
    for number in 1...15 { desk.capture("task \(number)") }
    _ = open(dropbox, snapshots: snapshotFile(home))
    for number in 16...40 { desk.capture("task \(number)") }

    let (second, secondLog) = open(dropbox, snapshots: snapshotFile(home))

    #expect(secondLog.wholeReadCount == 0)
    #expect(titles(second) == Set((1...40).map { "task \($0)" }))
  }

  @Test(
    "an edit of another Mac that sorts before the snapshot is put in its place, not on top",
    .scenario("state-snapshot", "A late edit"))
  func lateEditOfAnotherMacKeepsItsPlace() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = DeviceFilesEventLog(directory: dropbox.url, deviceID: DeviceID("desk"))
    try desk.append([captured("t1", "milk", id: "d1", device: "desk", lamport: 1)])
    try desk.append(
      (2...30).map { captured("t\($0)", "task \($0)", id: "d\($0)", device: "desk", lamport: UInt64($0)) })
    try desk.append([renamed("t1", to: "oat milk", id: "d31", device: "desk", lamport: 31)])
    _ = open(dropbox, snapshots: snapshotFile(home))
    // The laptop renamed it while it was away, at a lower counter; its file reaches the folder only now.
    let laptop = DeviceFilesEventLog(directory: dropbox.url, deviceID: DeviceID("laptop"))
    try laptop.append([renamed("t1", to: "soy milk", id: "l1", device: "laptop", lamport: 2)])

    let (second, _) = open(dropbox, snapshots: snapshotFile(home))

    #expect(titles(second).contains("oat milk"))
    #expect(!titles(second).contains("soy milk"))
  }

  @Test(
    "a log that was replaced is read afresh, whatever the snapshot says", .scenario("state-snapshot", "A replaced log"))
  func replacedLogIsReadAfresh() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    for number in 1...30 { desk.capture("task \(number)") }
    _ = open(dropbox, snapshots: snapshotFile(home))
    try FileManager.default.removeItem(at: dropbox.file("events-desk.jsonl"))
    let fresh = DeviceFilesEventLog(directory: dropbox.url, deviceID: DeviceID("desk"))
    try fresh.append([captured("n1", "only this", id: "n1", device: "desk", lamport: 1)])

    let (second, _) = open(dropbox, snapshots: snapshotFile(home))

    #expect(titles(second) == ["only this"])
  }

  @Test(
    "a snapshot file that is damaged is ignored, and the log is read whole",
    .scenario("state-snapshot", "A damaged snapshot"))
  func damagedSnapshotIsIgnored() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    for number in 1...30 { desk.capture("task \(number)") }
    _ = open(dropbox, snapshots: snapshotFile(home))
    try "{\"revision\":".write(to: home.file("home/.luthor/state-snapshot.json"), atomically: true, encoding: .utf8)

    let (second, secondLog) = open(dropbox, snapshots: snapshotFile(home))

    #expect(secondLog.wholeReadCount == 1)
    #expect(titles(second).count == 30)
  }

  @Test(
    "a damaged line read before the snapshot is still reported after it",
    .scenario("state-snapshot", "A damaged line is still reported"))
  func damagedLineIsStillReported() throws {
    let dropbox = try TemporaryDirectory()
    let home = try TemporaryDirectory()
    defer {
      dropbox.remove()
      home.remove()
    }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    for number in 1...30 { desk.capture("task \(number)") }
    let handle = try FileHandle(forWritingTo: dropbox.file("events-desk.jsonl"))
    try handle.seekToEnd()
    try handle.write(contentsOf: Data("garbage\n".utf8))
    try handle.close()
    let (first, _) = open(dropbox, snapshots: snapshotFile(home))
    #expect(first.logProblems.count == 1)

    let (second, secondLog) = open(dropbox, snapshots: snapshotFile(home))

    #expect(secondLog.wholeReadCount == 0)
    #expect(second.logProblems == first.logProblems)
  }

  @Test(
    "without a snapshot file the app reads the log as it always did", .scenario("state-snapshot", "No snapshot file"))
  func noSnapshotFileChangesNothing() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    for number in 1...30 { desk.capture("task \(number)") }

    #expect(titles(launchApp(sharing: dropbox.url, as: "desk")).count == 30)
  }
}
