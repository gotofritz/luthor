import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the log is compacted and a state was saved")
struct LogCompactorSnapshotTests {
  private let manyEdits: [EventEnvelope] = [
    captured("t1", "milk", id: "e1", lamport: 1),
    renamed("t1", to: "buy milk", id: "e2", lamport: 2),
    renamed("t1", to: "buy oat milk", id: "e3", lamport: 3),
  ]

  private func configuration(logAt file: URL) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": file.path], home: file.deletingLastPathComponent())
  }

  @Test(
    "a saved snapshot of the old log is dropped, as the cursor in it points into files that are gone",
    .scenario("log-compaction", "The snapshot is dropped"))
  func theSnapshotIsDropped() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(manyEdits)
    let snapshots = config.makeSnapshotFile()
    let reading = try config.makeEventLog().readReportingProblems()
    try snapshots.save(
      StateSnapshot(
        state: LibraryState.replay(reading.events), cursor: try #require(reading.cursor), last: manyEdits.last,
        lamport: 5, problems: []))

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    #expect(try snapshots.load() == nil)
  }

  @Test(
    "the snapshot of a Mac sits in its own folder, for the log and the device that made it",
    .scenario("log-compaction", "The snapshot's place"))
  func snapshotLocation() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let one = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.file("Dropbox").path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let other = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.file("Dropbox").path, "LUTHOR_DEVICE_ID": "laptop"], home: dir.url)

    #expect(one.snapshotURL == dir.file(".luthor/state-snapshot.json"))
    #expect(one.makeSnapshotFile().location != other.makeSnapshotFile().location)
  }
}
