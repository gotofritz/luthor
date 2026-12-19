import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("When Settings lists the devices of the shared folder")
struct StorageControllerDevicesTests {
  private func controller(in dir: TemporaryDirectory, device: String = "desk") -> StorageController {
    let controller = StorageController(
      saved: nil, home: dir.url, deviceID: DeviceID(device), save: { _ in })
    controller.sharedFolder = dir.url
    controller.handshake = CompactionHandshake(directory: dir.url, deviceID: DeviceID(device))
    controller.now = { "2026-12-11T10:00:00Z" }
    controller.disconnection = { _ in throw EventLogError.ioFailure("not in this test") }
    return controller
  }

  private func write(_ device: String, in dir: TemporaryDirectory, at seconds: Int64) throws {
    try DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID(device)).append([
      EventEnvelope(
        id: EventID("\(device)-e1"), deviceID: DeviceID(device), lamport: 1,
        payload: .taskCaptured(
          TaskCaptured(taskID: TaskID(device), title: device, contextID: .default, createdOn: nil, parentID: nil)),
        writtenAt: Timestamp(secondsSince1970: seconds))
    ])
  }

  @Test(
    "a device that wrote within thirty days needs its name typed, an older one does not",
    .scenario("connected-devices", "A recent device"))
  func recentDevicesNeedConfirmation() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    // 2026-12-11T10:00:00Z is 1_796_983_200 seconds after the epoch.
    try write("recent", in: dir, at: 1_796_983_200 - 29 * 86_400)
    try write("old", in: dir, at: 1_796_983_200 - 31 * 86_400)
    let controller = controller(in: dir)

    controller.refreshDevices()

    #expect(controller.requiresConfirmation(toDisconnect: "recent"))
    #expect(!controller.requiresConfirmation(toDisconnect: "old"))
    #expect(controller.requiresConfirmation(toDisconnect: "unknown"))
  }

  @Test(
    "forgetting a disconnected device takes it off the list and reads its files again",
    .scenario("connected-devices", "Forgetting"))
  func forgettingBringsItBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("laptop", in: dir, at: 1_700_000_000)
    try RetiredDevices(directory: dir.url).retire(
      RetiredDevice(device: "laptop", retiredBy: "desk", retiredAt: "2026-12-01T10:00:00Z", compaction: "r1"))
    let controller = controller(in: dir)
    controller.refreshDevices()
    #expect(controller.devices.isEmpty)
    #expect(controller.retiredDevices.map(\.device) == ["laptop"])

    controller.forget("laptop")

    #expect(controller.retiredDevices.isEmpty)
    #expect(controller.devices.map(\.token) == ["laptop"])
  }

  @Test(
    "a Mac that was disconnected does not start a compaction or a disconnect",
    .scenario("connected-devices", "Starts nothing"))
  func aDisconnectedMacStartsNothing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try RetiredDevices(directory: dir.url).retire(
      RetiredDevice(device: "desk", retiredBy: "laptop", retiredAt: "2026-12-01T10:00:00Z", compaction: "r1"))
    let controller = controller(in: dir)
    controller.compaction = { throw EventLogError.ioFailure("must not run") }
    controller.refreshCompaction()

    controller.startCompaction()
    controller.disconnect("laptop", typedName: "laptop")

    #expect(controller.thisDeviceRetirement?.retiredBy == "laptop")
    #expect(controller.compactionProgress == .idle)
    #expect(try controller.handshake?.openRequest() == nil)
  }

  @Test(
    "starting fresh with no disconnection does nothing",
    .scenario("connected-devices", "Starting fresh without a disconnection"))
  func startingFreshNeedsADisconnection() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", in: dir, at: 1_700_000_000)
    let controller = controller(in: dir)
    var started = 0
    controller.startedFresh = { started += 1 }

    controller.startFresh()

    #expect(started == 0)
    #expect(FileManager.default.fileExists(atPath: dir.file("events-desk.jsonl").path))
  }

  @Test(
    "without a shared folder there is nothing to list or disconnect", .scenario("connected-devices", "No shared folder")
  )
  func noSharedFolder() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let controller = StorageController(saved: nil, home: dir.url, deviceID: DeviceID("desk"), save: { _ in })

    controller.refreshDevices()
    controller.disconnect("laptop", typedName: "laptop")

    #expect(controller.devices.isEmpty)
    #expect(controller.compactionMessage != nil)
  }
}
