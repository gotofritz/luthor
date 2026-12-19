import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When no setting has ever been changed")
struct DefaultSettingsTests {
  @Test("the built-in defaults apply", .scenario("settings", "The built-in defaults"))
  func builtInDefaultsApply() {
    let settings = LibraryState.replay([]).settings(for: .default)

    #expect(settings.defaultEstimateMinutes == 5)
    #expect(settings.dayStart == 540)
  }

  @Test("the default context is the built-in default context", .scenario("settings", "The built-in default context"))
  func defaultContextIsTheBuiltInOne() {
    #expect(LibraryState.replay([]).defaultContextID == .default)
  }
}

@Suite("When a global setting is changed")
struct GlobalSettingReplayTests {
  @Test("every context resolves to the new value", .scenario("settings", "The global value"))
  func everyContextResolvesToIt() {
    let state = LibraryState.replay([
      contextCreated("work", "Work", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
    ])

    #expect(state.settings(for: .default).defaultEstimateMinutes == 20)
    #expect(state.settings(for: ContextID("work")).defaultEstimateMinutes == 20)
    #expect(state.globalSettings.defaultEstimateMinutes == 20)
  }

  @Test("the last value wins", .scenario("settings", "The last value wins"))
  func lastValueWins() {
    let state = LibraryState.replay([
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: "30", lamport: 2),
    ])

    #expect(state.globalSettings.defaultEstimateMinutes == 30)
  }

  @Test("clearing it falls back to the built-in default", .scenario("settings", "Cleared falls back"))
  func clearingFallsBackToTheBuiltInDefault() {
    let state = LibraryState.replay([
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: nil, lamport: 2),
    ])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }

  @Test(
    "a value that fails to parse is ignored, as an unknown value would be",
    .scenario("settings", "A value that does not parse"))
  func unparsableValueIsIgnored() {
    let state = LibraryState.replay([settingChanged(.defaultEstimateMinutes, to: "not a number", lamport: 1)])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }
}

@Suite("When a setting is overridden for a context")
struct ContextSettingOverrideReplayTests {
  static let base = [contextCreated("work", "Work", lamport: 1)]

  @Test(
    "that context resolves to the override; others still resolve to the global value",
    .scenario("settings", "An override"))
  func onlyThatContextSeesTheOverride() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
        settingChanged(.defaultEstimateMinutes, to: "5", context: "work", lamport: 3),
      ])

    #expect(state.settings(for: ContextID("work")).defaultEstimateMinutes == 5)
    #expect(state.settings(for: .default).defaultEstimateMinutes == 20)
    #expect(state.isOverridden(.defaultEstimateMinutes, in: ContextID("work")))
    #expect(!state.isOverridden(.defaultEstimateMinutes, in: .default))
  }

  @Test("clearing the override falls back to the global value", .scenario("settings", "An override cleared"))
  func clearingFallsBackToTheGlobalValue() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
        settingChanged(.defaultEstimateMinutes, to: "5", context: "work", lamport: 3),
        settingChanged(.defaultEstimateMinutes, to: nil, context: "work", lamport: 4),
      ])

    #expect(state.settings(for: ContextID("work")).defaultEstimateMinutes == 20)
    #expect(!state.isOverridden(.defaultEstimateMinutes, in: ContextID("work")))
  }

  @Test("the day start is overridden for one context alone", .scenario("settings", "The day start for one context"))
  func dayStartIsOverriddenForOneContextAlone() {
    let state = LibraryState.replay(Self.base + [settingChanged(.dayStart, to: "480", context: "work", lamport: 2)])

    #expect(state.settings(for: ContextID("work")).dayStart == 480)
    #expect(state.settings(for: .default).dayStart == 540)
  }

  @Test(
    "an override for a context that is not active is ignored",
    .scenario("settings", "An override for an unknown context"))
  func overrideForAnUnknownContextIsIgnored() {
    let state = LibraryState.replay([settingChanged(.defaultEstimateMinutes, to: "5", context: "gone", lamport: 1)])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }
}

@Suite("When the default context is changed")
struct DefaultContextSettingReplayTests {
  @Test("the library resolves to it")
  func libraryResolvesToIt() {
    let state = LibraryState.replay([
      contextCreated("work", "Work", lamport: 1),
      settingChanged(.defaultContextID, to: "work", lamport: 2),
    ])

    #expect(state.defaultContextID == ContextID("work"))
  }

  @Test(
    "a default context that no longer exists falls back to the built-in default context",
    .scenario("settings", "A default context that is gone"))
  func unknownDefaultContextFallsBack() {
    let state = LibraryState.replay([settingChanged(.defaultContextID, to: "gone", lamport: 1)])

    #expect(state.defaultContextID == .default)
  }
}

@Suite("When the furthest day a calendar is imported to is set")
struct MaxCalendarFutureSettingTests {
  @Test("it is 6 months until changed", .scenario("settings", "Six months"))
  func sixMonthsByDefault() {
    #expect(LibraryState.replay([]).globalSettings.maxCalendarFutureMonths == 6)
  }

  @Test("the global value is used", .scenario("settings", "A global value"))
  func globalValueIsUsed() {
    let state = LibraryState.replay([settingChanged(.maxCalendarFutureMonths, to: "12", lamport: 1)])

    #expect(state.globalSettings.maxCalendarFutureMonths == 12)
  }

  @Test("a value that is not a number of months from 1 to 60 is ignored", .scenario("settings", "A bad value"))
  func badValuesAreIgnored() {
    for bad in ["0", "-3", "61", "soon"] {
      let state = LibraryState.replay([settingChanged(.maxCalendarFutureMonths, to: bad, lamport: 1)])

      #expect(state.globalSettings.maxCalendarFutureMonths == 6)
    }
  }
}
