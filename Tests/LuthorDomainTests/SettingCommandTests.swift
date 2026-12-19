import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When a global setting is changed by command")
struct ChangeGlobalSettingCommandTests {
  @Test("it writes one SettingChanged with no context", .scenario("settings", "Changed"))
  func changingWritesSettingChanged() throws {
    let events = try makeCommands().changeSetting(.defaultEstimateMinutes, to: "25", log: [])

    #expect(events == [settingChanged(.defaultEstimateMinutes, to: "25", id: "id-1", lamport: 1)])
  }

  @Test("clearing it writes one SettingChanged with no value", .scenario("settings", "Cleared"))
  func clearingWritesSettingChangedWithoutValue() throws {
    let log = [settingChanged(.defaultEstimateMinutes, to: "25", lamport: 1)]

    let events = try makeCommands().changeSetting(.defaultEstimateMinutes, to: nil, log: log)

    #expect(events == [settingChanged(.defaultEstimateMinutes, to: nil, id: "id-1", lamport: 2)])
  }

  @Test("giving a setting the value it has writes nothing", .scenario("settings", "The same value"))
  func sameValueWritesNothing() throws {
    let log = [settingChanged(.defaultEstimateMinutes, to: "25", lamport: 1)]

    #expect(try makeCommands().changeSetting(.defaultEstimateMinutes, to: "25", log: log) == [])
  }

  @Test("clearing a setting that is not set writes nothing", .scenario("settings", "Clearing what is not set"))
  func clearingUnsetWritesNothing() throws {
    #expect(try makeCommands().changeSetting(.defaultEstimateMinutes, to: nil, log: []) == [])
  }
}

@Suite("When a setting is overridden for a context by command")
struct ChangeContextSettingCommandTests {
  static let log = [contextCreated("work", "Work", lamport: 1)]

  @Test("it writes one SettingChanged carrying the context", .scenario("settings", "Overridden"))
  func overridingWritesSettingChanged() throws {
    let events = try makeCommands().changeSetting(
      .defaultEstimateMinutes, to: "10", for: ContextID("work"), log: Self.log)

    #expect(events == [settingChanged(.defaultEstimateMinutes, to: "10", context: "work", id: "id-1", lamport: 2)])
  }

  @Test("clearing the override writes one SettingChanged with no value", .scenario("settings", "Override cleared"))
  func clearingWritesSettingChangedWithoutValue() throws {
    let log = Self.log + [settingChanged(.defaultEstimateMinutes, to: "10", context: "work", lamport: 2)]

    let events = try makeCommands().changeSetting(.defaultEstimateMinutes, to: nil, for: ContextID("work"), log: log)

    #expect(events == [settingChanged(.defaultEstimateMinutes, to: nil, context: "work", id: "id-1", lamport: 3)])
  }

  @Test("giving the override the value it has writes nothing", .scenario("settings", "The same override"))
  func sameValueWritesNothing() throws {
    let log = Self.log + [settingChanged(.defaultEstimateMinutes, to: "10", context: "work", lamport: 2)]

    #expect(try makeCommands().changeSetting(.defaultEstimateMinutes, to: "10", for: ContextID("work"), log: log) == [])
  }

  @Test(
    "overriding a setting for a context that does not exist is refused",
    .scenario("settings", "An override for an unknown context"))
  func unknownContextIsRefused() {
    #expect(throws: CommandError.noContext(ContextID("gone"))) {
      try makeCommands().changeSetting(.defaultEstimateMinutes, to: "10", for: ContextID("gone"), log: [])
    }
  }
}

@Suite("When the default context is set by command")
struct SetDefaultContextCommandTests {
  @Test("it writes one SettingChanged for defaultContextID", .scenario("settings", "Chosen"))
  func settingWritesSettingChanged() throws {
    let log = [contextCreated("work", "Work", lamport: 1)]

    let events = try makeCommands().setDefaultContext(ContextID("work"), log: log)

    #expect(events == [settingChanged(.defaultContextID, to: "work", id: "id-1", lamport: 2)])
  }

  @Test(
    "setting it to a context that does not exist is refused", .scenario("settings", "An unknown default context chosen")
  )
  func unknownContextIsRefused() {
    #expect(throws: CommandError.noContext(ContextID("gone"))) {
      try makeCommands().setDefaultContext(ContextID("gone"), log: [])
    }
  }
}
