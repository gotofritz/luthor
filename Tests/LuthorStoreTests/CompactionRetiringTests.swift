import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a compaction retires devices")
struct CompactionRetiringTests {
  private static let fiveMinutesIn = Date(timeIntervalSince1970: 1_792_425_900)

  private func handshake(_ device: String, in dir: TemporaryDirectory) -> CompactionHandshake {
    CompactionHandshake(directory: dir.url, deviceID: DeviceID(device), now: { Self.fiveMinutesIn })
  }

  private func write(_ device: String, in dir: TemporaryDirectory) throws {
    try DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID(device)).append([
      captured("\(device)-t", "\(device) task", id: "\(device)-e1", device: device, lamport: 1)
    ])
  }

  private func configuration(_ device: String, in dir: TemporaryDirectory) -> LuthorConfiguration {
    LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": device], home: dir.file("home"))
  }

  @Test(
    "the request names them, and a request that names none reads as before",
    .scenario("connected-devices", "The request names them"))
  func theRequestNamesThem() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let desk = handshake("desk", in: dir)

    let request = try desk.request(id: "r1", at: "2026-10-19T16:00:00Z", retiring: ["laptop"])

    #expect(request.retiring == ["laptop"])
    #expect(try handshake("phone", in: dir).openRequest()?.retiring == ["laptop"])
    try desk.cancel(request)
    let plain = try desk.request(id: "r2", at: "2026-10-19T16:00:00Z")
    #expect(plain.retiring.isEmpty)
    let old = Data(#"{"device":"desk","id":"r3","requestedAt":"2026-10-19T16:00:00Z"}"#.utf8)
    #expect(try JSONDecoder().decode(CompactionRequest.self, from: old).retiring.isEmpty)
  }

  @Test(
    "the asker does not wait for a device it retires, but waits for the others",
    .scenario("connected-devices", "No waiting for the retired"))
  func noWaitingForTheRetired() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    for device in ["desk", "laptop", "phone"] { try write(device, in: dir) }
    let desk = handshake("desk", in: dir)

    let request = try desk.request(id: "r1", at: "2026-10-19T16:00:00Z", retiring: ["laptop"])

    #expect(try desk.waitingFor(request) == ["phone"])
  }

  @Test("the device that cancelled a request can be told", .scenario("connected-devices", "Who cancelled"))
  func whoCancelled() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let desk = handshake("desk", in: dir)
    let request = try desk.request(id: "r1", at: "2026-10-19T16:00:00Z", retiring: ["laptop"])
    #expect(try desk.cancellation(of: request.id) == nil)

    try handshake("laptop", in: dir).cancel(request)

    #expect(try desk.cancellation(of: request.id) == "laptop")
  }

  @Test(
    "the compaction keeps the library, sets the retired device's file aside and records the retirement",
    .scenario("connected-devices", "The compaction retires"))
  func theCompactionRetires() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", in: dir)
    try write("laptop", in: dir)
    try write("phone", in: dir)

    try LogCompactor.compact(
      configuration: configuration("desk", in: dir), ids: SequentialIDs(), stamp: "s", retiring: ["laptop"],
      at: "2026-12-11T10:00:00Z", compaction: "r1")

    let retired = try #require(try RetiredDevices(directory: dir.url).record(for: "laptop"))
    #expect(
      retired == RetiredDevice(device: "laptop", retiredBy: "desk", retiredAt: "2026-12-11T10:00:00Z", compaction: "r1")
    )
    #expect(try RetiredDevices(directory: dir.url).record(for: "phone") == nil)
    #expect(FileManager.default.fileExists(atPath: dir.file("events-laptop.jsonl.compacted-s").path))
    let titles = LibraryState.replay(try configuration("desk", in: dir).makeEventLog().readAll())
      .export().items.map(\.title)
    #expect(titles.sorted() == ["desk task", "laptop task", "phone task"])
  }

  @Test("this Mac cannot retire itself, and nothing is changed", .scenario("connected-devices", "No self-retirement"))
  func noSelfRetirement() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try write("desk", in: dir)
    try write("laptop", in: dir)

    #expect(throws: EventLogError.self) {
      try LogCompactor.compact(
        configuration: configuration("desk", in: dir), ids: SequentialIDs(), stamp: "s", retiring: ["desk"],
        at: "2026-12-11T10:00:00Z", compaction: "r1")
    }

    #expect(FileManager.default.fileExists(atPath: dir.file("events-laptop.jsonl").path))
    #expect(try RetiredDevices(directory: dir.url).all().isEmpty)
  }
}
