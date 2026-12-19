import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

/// Two or three Macs sharing a Dropbox folder, each with the Settings → This Mac controller the app builds for it.
@MainActor
private struct Mac {
  let name: String
  let folder: TemporaryDirectory
  let configuration: LuthorConfiguration
  let controller: StorageController
  let library: LibraryViewModel

  init(_ name: String, in folder: TemporaryDirectory, ids: [String] = []) {
    self.name = name
    self.folder = folder
    let configuration = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": folder.url.path, "LUTHOR_DEVICE_ID": name], home: folder.file("home-\(name)"))
    self.configuration = configuration
    library = launchApp(configuration: configuration)
    let controller = StorageController(
      saved: LogStorage(kind: .dropbox, dropboxFolder: folder.url), home: folder.file("home-\(name)"),
      deviceID: DeviceID(name), save: { _ in })
    controller.handshake = configuration.makeCompactionHandshake()
    controller.sharedFolder = folder.url
    controller.now = { ISO8601DateFormatter().string(from: Date()) }
    var queue = ids
    controller.makeID = { queue.isEmpty ? UUID().uuidString : queue.removeFirst() }
    controller.compaction = {
      try LogCompactor.compact(configuration: configuration, ids: UUIDGenerator(), stamp: "s-\(name)")
    }
    controller.disconnection = { request in
      try LogCompactor.compact(
        configuration: configuration, ids: UUIDGenerator(), stamp: "s-\(name)", retiring: request.retiring,
        at: request.requestedAt, compaction: request.id)
    }
    self.controller = controller
    controller.refreshCompaction()
    controller.refreshDevices()
  }

  func sync() {
    controller.refreshCompaction()
    library.reload()
  }
}

@MainActor
@Suite("Given Macs sharing a Dropbox folder and one of them no longer used")
struct ConnectedDevicesFlowTests {
  private func threeMacs(_ folder: TemporaryDirectory) -> (desk: Mac, laptop: Mac) {
    let desk = Mac("desk", in: folder)
    let laptop = Mac("laptop", in: folder)
    desk.library.capture("buy milk")
    laptop.library.capture("call the bank")
    desk.controller.refreshDevices()
    return (desk, laptop)
  }

  @Test(
    "the Connected Devices list shows every Mac that has a file there, and which one this is",
    .scenario("connected-devices", "The list in the window"))
  func theListShowsEveryMac() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, _) = threeMacs(folder)

    #expect(desk.controller.devices.map(\.token) == ["desk", "laptop"])
    #expect(desk.controller.devices.map(\.isThisDevice) == [true, false])
    #expect(desk.controller.devices.map(\.events) == [desk.controller.devices[0].events, 1])
  }

  @Test(
    "disconnecting a Mac that is used asks for its name first, and nothing happens without it",
    .scenario("connected-devices", "Not without the name"))
  func recentlyUsedNeedsConfirmation() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, _) = threeMacs(folder)

    #expect(desk.controller.requiresConfirmation(toDisconnect: "laptop"))
    desk.controller.disconnect("laptop", typedName: "lap")

    #expect(desk.controller.compactionProgress == .idle)
    #expect(desk.controller.compactionMessage != nil)
    #expect(try desk.configuration.makeCompactionHandshake()?.openRequest() == nil)
  }

  @Test(
    "an unused Mac is disconnected, its tasks stay, and its file is set aside",
    .scenario("connected-devices", "An unused Mac"))
  func disconnectingAnUnusedMac() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, _) = threeMacs(folder)

    desk.controller.disconnect("laptop", typedName: "laptop")
    #expect(desk.controller.compactionProgress == .ready)
    desk.controller.finishCompaction()
    desk.library.reload()
    desk.controller.refreshDevices()

    #expect(desk.library.tasks.map(\.title).sorted() == ["buy milk", "call the bank"])
    #expect(desk.controller.devices.map(\.token) == ["desk"])
    #expect(desk.controller.retiredDevices.map(\.device) == ["laptop"])
    #expect(desk.controller.retiredDevices.first?.retiredBy == "desk")
    #expect(FileManager.default.fileExists(atPath: folder.file("events-laptop.jsonl.compacted-s-desk").path))
    #expect(desk.controller.compactionProgress == .idle)
  }

  @Test("this Mac cannot disconnect itself", .scenario("connected-devices", "No self-disconnect"))
  func noSelfDisconnect() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, _) = threeMacs(folder)

    desk.controller.disconnect("desk", typedName: "desk")

    #expect(desk.controller.compactionProgress == .idle)
    #expect(desk.controller.compactionMessage != nil)
  }

  @Test(
    "a Mac that is alive says no, and the Mac that asked can go ahead anyway",
    .scenario("connected-devices", "A Mac that is alive can decline"))
  func aMacThatIsAliveCanDecline() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, laptop) = threeMacs(folder)
    desk.controller.disconnect("laptop", typedName: "laptop")

    laptop.sync()
    #expect(laptop.controller.disconnectNotice?.device == "desk")
    laptop.controller.stayConnected()
    desk.sync()

    #expect(desk.controller.compactionProgress == .idle)
    #expect(desk.controller.declinedDisconnect == "laptop")
    #expect(try desk.configuration.makeCompactionHandshake()?.openRequest() == nil)

    desk.controller.forceDisconnect("laptop")
    desk.controller.refreshDevices()

    #expect(desk.controller.retiredDevices.map(\.device) == ["laptop"])
    #expect(desk.controller.declinedDisconnect == nil)
  }

  @Test(
    "two Macs disconnecting each other at once leave exactly one of them connected",
    .scenario("connected-devices", "Two Macs kick each other"))
  func twoMacsKickEachOther() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let desk = Mac("desk", in: folder, ids: ["r-1"])
    let laptop = Mac("laptop", in: folder, ids: ["r-2"])
    desk.library.capture("buy milk")
    laptop.library.capture("call the bank")
    desk.controller.refreshDevices()
    laptop.controller.refreshDevices()

    // Both ask in the same moment: each writes its request before the other's reaches the folder.
    desk.controller.disconnect("laptop", typedName: "laptop")
    try FileManager.default.removeItem(at: folder.file("compaction-r-1-request.json"))
    laptop.controller.disconnect("desk", typedName: "desk")
    let desksRequest = CompactionRequest(
      id: "r-1", device: "desk", requestedAt: ISO8601DateFormatter().string(from: Date()), retiring: ["laptop"])
    let encoder = JSONEncoder()
    try encoder.encode(desksRequest).write(to: folder.file("compaction-r-1-request.json"))

    // Every Mac reads the same open request: the lowest ID, the desk's.
    desk.sync()
    laptop.sync()
    #expect(laptop.controller.compactionProgress == .pausedForOther("desk"))
    #expect(desk.controller.compactionProgress == .ready)
    desk.controller.finishCompaction()
    laptop.sync()

    #expect(laptop.controller.thisDeviceRetirement?.retiredBy == "desk")
    desk.library.reload()
    #expect(desk.library.tasks.map(\.title).sorted() == ["buy milk", "call the bank"])
    // The Mac that lost cannot start a compaction of its own.
    laptop.controller.disconnect("desk", typedName: "desk")
    #expect(try desk.configuration.makeCompactionHandshake()?.openRequest() == nil)
  }

  @Test(
    "a disconnected Mac writes nothing until it chooses, and rejoining brings its offline changes back",
    .scenario("connected-devices", "Nothing until it chooses"))
  func aDisconnectedMacRejoins() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, laptop) = threeMacs(folder)
    let oldFile = try String(contentsOf: folder.file("events-laptop.jsonl"), encoding: .utf8)
    desk.controller.disconnect("laptop", typedName: "laptop")
    desk.controller.finishCompaction()

    // Dropbox puts the laptop's file back with what it wrote offline.
    let offline = EventEnvelope(
      id: EventID("offline-1"), deviceID: DeviceID("laptop"), lamport: 99,
      payload: .taskCaptured(
        TaskCaptured(
          taskID: TaskID("offline"), title: "written offline", contextID: .default, createdOn: nil, parentID: nil)))
    try oldFile.write(to: folder.file("events-laptop.jsonl"), atomically: true, encoding: .utf8)
    try JSONLinesEventLog(fileURL: folder.file("events-laptop.jsonl")).append([offline])

    laptop.sync()
    #expect(laptop.controller.thisDeviceRetirement?.retiredBy == "desk")
    laptop.library.capture("while disconnected")
    #expect(laptop.library.tasks.map(\.title).contains("while disconnected") == false)
    desk.library.reload()
    #expect(desk.library.tasks.map(\.title).contains("written offline") == false)

    laptop.controller.rejoin()
    laptop.library.reload()
    laptop.library.capture("back again")
    desk.library.reload()

    #expect(laptop.controller.thisDeviceRetirement == nil)
    #expect(desk.library.tasks.map(\.title).contains("written offline"))
    #expect(desk.library.tasks.map(\.title).contains("back again"))
    #expect(desk.library.tasks.map(\.title).contains("buy milk"))
  }

  @Test(
    "starting fresh sets the Mac's own files aside, keeps its record in the list and deletes nothing",
    .scenario("connected-devices", "Starting fresh"))
  func startingFresh() throws {
    let folder = try TemporaryDirectory()
    defer { folder.remove() }
    let (desk, laptop) = threeMacs(folder)
    let oldFile = try String(contentsOf: folder.file("events-laptop.jsonl"), encoding: .utf8)
    desk.controller.disconnect("laptop", typedName: "laptop")
    desk.controller.finishCompaction()
    try oldFile.write(to: folder.file("events-laptop.jsonl"), atomically: true, encoding: .utf8)
    laptop.sync()
    var started = 0
    laptop.controller.startedFresh = { started += 1 }

    laptop.controller.startFresh()

    #expect(started == 1)
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.url.path)
    let laptopFiles = names.filter { $0.hasPrefix("events-laptop") && !$0.contains(".compacted-") }
    #expect(!laptopFiles.isEmpty)
    #expect(laptopFiles.allSatisfy { $0.contains(".retired-") })
    #expect(try RetiredDevices(directory: folder.url).record(for: "laptop") != nil)
  }
}
