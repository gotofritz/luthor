import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When commands have a wall clock")
struct CommandClockTests {
  private let noon = Timestamp(secondsSince1970: 1_796_816_221)

  @Test("every event of a command carries the time it was written")
  func everyEventCarriesTheTime() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs(), clock: FixedWallClock(noon))

    let events = try commands.capture(title: "Buy milk !a", in: .default, log: [])

    #expect(events.count > 1)
    #expect(events.allSatisfy { $0.writtenAt == noon })
  }

  @Test("a later command carries the later time")
  func aLaterCommandCarriesTheLaterTime() throws {
    let clock = FixedWallClock(noon)
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs(), clock: clock)
    let first = try commands.capture(title: "Buy milk", in: .default, log: [])
    clock.time = Timestamp(secondsSince1970: noon.secondsSince1970 + 60)

    let second = try commands.capture(title: "Pay rent", in: .default, log: first)

    #expect(first.map(\.writtenAt) == [noon])
    #expect(second.map(\.writtenAt) == [clock.time])
  }

  @Test("an import writes its events with the time of the import")
  func anImportCarriesTheTime() throws {
    let source = try Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()).capture(
      title: "Buy milk", in: .default, log: [])
    let export = LibraryState.replay(source).export()
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs(), clock: FixedWallClock(noon))

    let events = try commands.importLibrary(export, log: [])

    #expect(!events.isEmpty)
    #expect(events.allSatisfy { $0.writtenAt == noon })
  }

  @Test("without a clock, events carry no time")
  func withoutAClockNoTime() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "Buy milk", in: .default, log: [])

    #expect(events.allSatisfy { $0.writtenAt == nil })
  }

  @Test("the time does not change what the events mean: replay ignores it")
  func replayIgnoresTheTime() throws {
    let timed = try Commands(deviceID: DeviceID("mac"), ids: SequentialIDs(), clock: FixedWallClock(noon))
      .capture(title: "Buy milk", in: .default, log: [])
    let untimed = try Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
      .capture(title: "Buy milk", in: .default, log: [])

    #expect(LibraryState.replay(timed).export() == LibraryState.replay(untimed).export())
  }
}
