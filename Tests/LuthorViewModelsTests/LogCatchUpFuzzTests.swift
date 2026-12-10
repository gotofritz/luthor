import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

/// A seeded generator (SplitMix64), so a failing run can be run again.
private struct ChunkGenerator: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }
}

/// Three devices write their own files in the shared folder, in chunks of any size and in any order, with the odd
/// damaged line, while this Mac catches up after each chunk. However it arrives, the state it holds must be the one
/// replay gives for what the folder holds.
@Suite("When a device catches up with a shared folder that grows in random chunks")
struct LogCatchUpFuzzTests {
  private static let seeds: [UInt64] = Array(1...60)
  private static let devices = ["air", "mini", "pad"].map { DeviceID($0) }

  /// The events of a synthetic log, shared out among the devices at random.
  private func shared(using generator: inout ChunkGenerator) -> [DeviceID: [EventEnvelope]] {
    var files: [DeviceID: [EventEnvelope]] = [:]
    for event in syntheticLog(years: 1).prefix(300) {
      let device = Self.devices.randomElement(using: &generator) ?? Self.devices[0]
      files[device, default: []].append(
        EventEnvelope(id: event.id, deviceID: device, lamport: event.lamport, payload: event.payload))
    }
    return files
  }

  @Test("the state after every chunk is the replay of what the folder holds", arguments: seeds)
  func stateAfterEveryChunkIsTheReplay(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = ChunkGenerator(state: seed)
    var waiting = shared(using: &generator)
    let writers = Dictionary(
      uniqueKeysWithValues: Self.devices.map { ($0, DeviceFilesEventLog(directory: dir.url, deviceID: $0)) })
    let reader = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("mac"))
    var snapshot = LogSnapshot()
    var written: [EventEnvelope] = []

    while waiting.values.contains(where: { !$0.isEmpty }) {
      let device =
        Self.devices.filter { !(waiting[$0] ?? []).isEmpty }.randomElement(using: &generator) ?? Self.devices[0]
      let chunk = Array((waiting[device] ?? []).prefix(Int.random(in: 1...40, using: &generator)))
      waiting[device]?.removeFirst(chunk.count)
      try writers[device]?.append(chunk)
      written += chunk

      snapshot = try LogCatchUp.run(snapshot, log: reader).snapshot

      #expect(snapshot.state == LibraryState.replay(written.sorted(by: EventEnvelope.replayOrder)))
      #expect(snapshot.held.events.count == written.count)
      #expect(snapshot.lamport == written.map(\.lamport).max())
    }
    #expect(snapshot.problems.isEmpty)
  }

  @Test(
    "with saved states, restarts and files sealed along the way, the state is still the replay", arguments: seeds)
  func savedStatesNeverChangeTheState(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = ChunkGenerator(state: seed)
    var waiting = shared(using: &generator)
    let writers = Dictionary(
      uniqueKeysWithValues: Self.devices.map {
        ($0, DeviceFilesEventLog(directory: dir.url, deviceID: $0, segmentBytes: 3_000))
      })
    let reader = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("mac"))
    let saved = StateSnapshotFile(url: dir.file("state-snapshot.json"), location: "fuzz", interval: 25)
    var snapshot = LogSnapshot()
    var written: [EventEnvelope] = []

    while waiting.values.contains(where: { !$0.isEmpty }) {
      let device =
        Self.devices.filter { !(waiting[$0] ?? []).isEmpty }.randomElement(using: &generator) ?? Self.devices[0]
      let chunk = Array((waiting[device] ?? []).prefix(Int.random(in: 1...40, using: &generator)))
      waiting[device]?.removeFirst(chunk.count)
      try writers[device]?.append(chunk)
      written += chunk
      if Int.random(in: 0..<4, using: &generator) == 0 {
        // A restart: nothing held but what the last save kept.
        snapshot = LogSnapshot()
        if let kept = try saved.load() {
          snapshot = LogSnapshot(
            state: kept.state, held: HeldLog(restoredAfter: kept.last, cursor: kept.cursor), problems: kept.problems,
            lamport: kept.lamport)
        }
      }

      snapshot = try LogCatchUp.run(snapshot, log: reader, saving: saved).snapshot

      #expect(snapshot.state == LibraryState.replay(written.sorted(by: EventEnvelope.replayOrder)))
      #expect(snapshot.lamport == written.map(\.lamport).max())
    }
    #expect(snapshot.problems.isEmpty)
  }

  @Test("a damaged line among the chunks is reported once and costs no event", arguments: seeds)
  func damagedLineIsReportedOnce(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = ChunkGenerator(state: seed)
    let device = Self.devices[0]
    let writer = DeviceFilesEventLog(directory: dir.url, deviceID: device)
    let file = dir.file("events-air.jsonl")
    let events = syntheticLog(years: 1).prefix(120).map {
      EventEnvelope(id: $0.id, deviceID: device, lamport: $0.lamport, payload: $0.payload)
    }
    let reader = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("mac"))
    var snapshot = LogSnapshot()
    var remaining = events[...]
    var damagedLines = 0

    while !remaining.isEmpty {
      let chunk = Array(remaining.prefix(Int.random(in: 1...30, using: &generator)))
      remaining = remaining.dropFirst(chunk.count)
      try writer.append(chunk)
      if Bool.random(using: &generator) {
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("{\"not\": an event\n".utf8))
        try handle.close()
        damagedLines += 1
      }
      snapshot = try LogCatchUp.run(snapshot, log: reader).snapshot
    }

    #expect(snapshot.state == LibraryState.replay(events))
    #expect(snapshot.problems.count == damagedLines)
    #expect(Set(snapshot.problems.map(\.line)).count == damagedLines)
  }
}
