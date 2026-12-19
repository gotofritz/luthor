import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a device has been disconnected from the shared folder")
struct RetiredDevicesTests {
  private func record(_ device: String, by other: String = "desk") -> RetiredDevice {
    RetiredDevice(device: device, retiredBy: other, retiredAt: "2026-12-11T10:00:00Z", compaction: "r1")
  }

  private func write(_ device: String, _ count: Int, in dir: TemporaryDirectory, from first: Int = 1) throws {
    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID(device))
    try log.append(
      (first..<(first + count)).map {
        captured("\(device)\($0)", "\(device) task", id: "\(device)-e\($0)", device: device, lamport: UInt64($0))
      })
  }

  @Test(
    "its record is a private file that reads back, and forgetting removes it",
    .scenario("connected-devices", "A record round trips"))
  func theRecordRoundTrips() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let retired = RetiredDevices(directory: dir.url)

    try retired.retire(record("laptop"))

    #expect(try retired.record(for: "laptop") == record("laptop"))
    #expect(try retired.all() == [record("laptop")])
    #expect(try permissions(of: dir.file("retired-laptop.json")) == 0o600)
    try retired.forget("laptop")
    #expect(try retired.record(for: "laptop") == nil)
    #expect(try retired.all().isEmpty)
  }

  @Test(
    "a folder with no records, or none yet, has no retired device", .scenario("connected-devices", "Nothing retired"))
  func nothingRetiredAtFirst() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    #expect(try RetiredDevices(directory: dir.url).all().isEmpty)
    #expect(try RetiredDevices(directory: dir.file("missing")).record(for: "laptop") == nil)
  }

  @Test(
    "a record that cannot be read is skipped, and a record under another name is not taken for it",
    .scenario("connected-devices", "Damaged records"))
  func damagedRecordsAreSkipped() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try Data("not json".utf8).write(to: dir.file("retired-laptop.json"))
    let retired = RetiredDevices(directory: dir.url)
    try retired.retire(record("phone"))
    try FileManager.default.moveItem(at: dir.file("retired-phone.json"), to: dir.file("retired-tablet.json"))

    #expect(try retired.all().isEmpty)
  }

  @Test(
    "the events of a retired device are not read, its segments and conflicted copies either",
    .scenario("connected-devices", "Its files are not read"))
  func itsFilesAreNotRead() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 1, in: dir)
    try write("laptop", 2, in: dir)
    let laptopLog = try String(contentsOf: dir.file("events-laptop.jsonl"), encoding: .utf8)
    try laptopLog.write(to: dir.file("events-laptop+000001.jsonl"), atomically: true, encoding: .utf8)
    try laptopLog.write(
      to: dir.file("events-laptop (conflicted copy 2026-12-11).jsonl"), atomically: true, encoding: .utf8)
    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("desk"))
    #expect(try log.readAll().count == 1 + 6)

    try RetiredDevices(directory: dir.url).retire(record("laptop"))

    #expect(try log.readAll().map(\.deviceID.rawValue) == ["desk"])
    #expect(try log.readReportingProblems().events.count == 1)
  }

  @Test(
    "a device whose name starts like the retired one is still read", .scenario("connected-devices", "A similar name"))
  func aSimilarNameIsNotRetired() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("mac", 1, in: dir)
    try write("mac-2", 1, in: dir)

    try RetiredDevices(directory: dir.url).retire(record("mac"))

    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("desk"))
    #expect(try log.readAll().map(\.deviceID.rawValue) == ["mac-2"])
  }

  @Test(
    "forgetting the record brings the device's events back",
    .scenario("connected-devices", "Forgetting brings them back"))
  func forgettingBringsThemBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("laptop", 2, in: dir)
    let retired = RetiredDevices(directory: dir.url)
    try retired.retire(record("laptop"))
    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("desk"))
    #expect(try log.readAll().isEmpty)

    try retired.forget("laptop")

    #expect(try log.readAll().count == 2)
  }

  @Test(
    "a reader that had read a device's file starts again when the device is retired",
    .scenario("connected-devices", "A reader starts again"))
  func anIncrementalReaderStartsAgain() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 1, in: dir)
    try write("laptop", 1, in: dir)
    let log = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("desk"))
    let cursor = try #require(try log.readReportingProblems().cursor)

    try RetiredDevices(directory: dir.url).retire(record("laptop"))

    #expect(try log.readIncrement(since: cursor) == nil)
  }

  @Test(
    "a retired device cannot append, and says why", .scenario("connected-devices", "A retired device cannot append"))
  func aRetiredDeviceCannotAppend() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let retired = RetiredDevices(directory: dir.url)
    let handshake = CompactionHandshake(directory: dir.url, deviceID: DeviceID("laptop"))
    let log = PausableEventLog(
      DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("laptop")), handshake: handshake, retired: retired)
    try log.append([captured("t1", "before", id: "e1", device: "laptop", lamport: 1)])
    try retired.retire(record("laptop"))

    do {
      try log.append([captured("t2", "after", id: "e2", device: "laptop", lamport: 2)])
      Issue.record("the append should have been refused")
    } catch {
      #expect("\(error)".contains("disconnected"))
    }
    try retired.forget("laptop")
    try log.append([captured("t3", "again", id: "e3", device: "laptop", lamport: 3)])
  }

  @Test(
    "the compaction handshake does not wait for a retired device",
    .scenario("connected-devices", "The handshake does not wait for it"))
  func theHandshakeDoesNotWaitForIt() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 1, in: dir)
    try write("laptop", 1, in: dir)
    try write("phone", 1, in: dir)
    try RetiredDevices(directory: dir.url).retire(record("laptop"))
    let desk = CompactionHandshake(directory: dir.url, deviceID: DeviceID("desk"))

    let request = try desk.request(id: "r1", at: ISO8601DateFormatter().string(from: Date()))

    #expect(try desk.waitingFor(request) == ["phone"])
  }
}
