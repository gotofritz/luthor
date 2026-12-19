import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the shared folder is scanned for the devices that use it")
struct ConnectedDevicesTests {
  private func write(
    _ device: String, _ count: Int, in dir: TemporaryDirectory, at time: Timestamp? = nil, segmentBytes: Int? = nil
  ) throws {
    let log = DeviceFilesEventLog(
      directory: dir.url, deviceID: DeviceID(device),
      segmentBytes: segmentBytes ?? DeviceFilesEventLog.defaultSegmentBytes)
    for number in 1...count {
      try log.append([
        EventEnvelope(
          id: EventID("\(device)-e\(number)"), deviceID: DeviceID(device), lamport: UInt64(number),
          payload: .taskCaptured(
            TaskCaptured(
              taskID: TaskID("\(device)\(number)"), title: "task", contextID: .default, createdOn: nil, parentID: nil)),
          writtenAt: time.map { Timestamp(secondsSince1970: $0.secondsSince1970 + Int64(number)) })
      ])
    }
  }

  @Test(
    "each device is listed once, with its files, its events and where it is this Mac",
    .scenario("connected-devices", "Each device is listed"))
  func eachDeviceIsListed() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 2, in: dir)
    try write("laptop", 3, in: dir, segmentBytes: 1)

    let devices = try DeviceDirectory.scan(directory: dir.url, thisDevice: "desk")

    #expect(devices.map(\.token) == ["desk", "laptop"])
    #expect(devices.map(\.events) == [2, 3])
    #expect(devices.map(\.isThisDevice) == [true, false])
    #expect(devices[0].files == 1)
    #expect(devices[1].files == 3)
  }

  @Test(
    "the last activity is the time of the newest event, or else the date of the newest file",
    .scenario("connected-devices", "Last activity"))
  func lastActivity() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let written = Timestamp(secondsSince1970: 1_700_000_000)
    try write("desk", 2, in: dir, at: written)
    try write("laptop", 1, in: dir)
    let modified = Date(timeIntervalSince1970: 1_600_000_000)
    try FileManager.default.setAttributes(
      [.modificationDate: modified], ofItemAtPath: dir.file("events-laptop.jsonl").path)

    let devices = try DeviceDirectory.scan(directory: dir.url, thisDevice: "desk")

    #expect(devices[0].lastActivity == Date(timeIntervalSince1970: 1_700_000_002))
    #expect(devices[1].lastActivity == modified)
  }

  @Test(
    "a conflicted copy counts for its device, and a retired device is not listed",
    .scenario("connected-devices", "Conflicts and retired devices"))
  func conflictsAndRetired() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 1, in: dir)
    try write("laptop", 2, in: dir)
    try write("phone", 1, in: dir)
    try FileManager.default.copyItem(
      at: dir.file("events-laptop.jsonl"), to: dir.file("events-laptop (conflicted copy).jsonl"))
    try RetiredDevices(directory: dir.url).retire(
      RetiredDevice(device: "phone", retiredBy: "desk", retiredAt: "2026-12-11T10:00:00Z", compaction: "r1"))

    let devices = try DeviceDirectory.scan(directory: dir.url, thisDevice: "desk")

    #expect(devices.map(\.token) == ["desk", "laptop"])
    #expect(devices[1].files == 2)
  }

  @Test("a missing folder has no devices", .scenario("connected-devices", "A missing folder"))
  func missingFolder() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }

    #expect(try DeviceDirectory.scan(directory: dir.file("nowhere"), thisDevice: "desk").isEmpty)
  }

  @Test(
    "setting a device's files aside renames them, segments and conflicted copies too, and touches no other",
    .scenario("connected-devices", "Files set aside"))
  func settingFilesAside() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", 1, in: dir)
    try write("laptop", 2, in: dir, segmentBytes: 1)
    try write("laptop-2", 1, in: dir)
    try FileManager.default.copyItem(
      at: dir.file("events-laptop.jsonl"), to: dir.file("events-laptop (conflicted copy).jsonl"))

    let moved = try DeviceDirectory.setAsideFiles(of: "laptop", in: dir.url, stamp: "s")

    #expect(moved == 3)
    let names = try FileManager.default.contentsOfDirectory(atPath: dir.url.path).sorted()
    #expect(names.contains("events-laptop.jsonl.retired-s"))
    #expect(names.contains("events-laptop+000001.jsonl.retired-s"))
    #expect(names.contains("events-laptop (conflicted copy).jsonl.retired-s"))
    #expect(names.contains("events-desk.jsonl") && names.contains("events-laptop-2.jsonl"))
    #expect(
      !names.contains { $0.hasPrefix("events-laptop") && $0.hasSuffix(".jsonl") && !$0.hasPrefix("events-laptop-2") })
    #expect(try DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("desk")).readAll().count == 2)
  }
}
