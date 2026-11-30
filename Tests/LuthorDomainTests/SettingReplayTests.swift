import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When no setting has ever been changed")
struct DefaultSettingsTests {
  @Test("the built-in defaults apply")
  func builtInDefaultsApply() {
    let settings = LibraryState.replay([]).settings(for: .default)

    #expect(settings.defaultEstimateMinutes == 5)
    #expect(settings.dayStart == 540)
  }

  @Test("the default view is the built-in default view")
  func defaultViewIsTheBuiltInOne() {
    #expect(LibraryState.replay([]).defaultViewID == .default)
  }
}

@Suite("When a global setting is changed")
struct GlobalSettingReplayTests {
  @Test("every view resolves to the new value")
  func everyViewResolvesToIt() {
    let state = LibraryState.replay([
      viewCreated("work", "Work", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
    ])

    #expect(state.settings(for: .default).defaultEstimateMinutes == 20)
    #expect(state.settings(for: ViewID("work")).defaultEstimateMinutes == 20)
    #expect(state.globalSettings.defaultEstimateMinutes == 20)
  }

  @Test("the last value wins")
  func lastValueWins() {
    let state = LibraryState.replay([
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: "30", lamport: 2),
    ])

    #expect(state.globalSettings.defaultEstimateMinutes == 30)
  }

  @Test("clearing it falls back to the built-in default")
  func clearingFallsBackToTheBuiltInDefault() {
    let state = LibraryState.replay([
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 1),
      settingChanged(.defaultEstimateMinutes, to: nil, lamport: 2),
    ])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }

  @Test("a value that fails to parse is ignored, as an unknown value would be")
  func unparsableValueIsIgnored() {
    let state = LibraryState.replay([settingChanged(.defaultEstimateMinutes, to: "not a number", lamport: 1)])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }
}

@Suite("When a setting is overridden for a view")
struct ViewSettingOverrideReplayTests {
  static let base = [viewCreated("work", "Work", lamport: 1)]

  @Test("that view resolves to the override; others still resolve to the global value")
  func onlyThatViewSeesTheOverride() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
        settingChanged(.defaultEstimateMinutes, to: "5", view: "work", lamport: 3),
      ])

    #expect(state.settings(for: ViewID("work")).defaultEstimateMinutes == 5)
    #expect(state.settings(for: .default).defaultEstimateMinutes == 20)
    #expect(state.isOverridden(.defaultEstimateMinutes, in: ViewID("work")))
    #expect(!state.isOverridden(.defaultEstimateMinutes, in: .default))
  }

  @Test("clearing the override falls back to the global value")
  func clearingFallsBackToTheGlobalValue() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.defaultEstimateMinutes, to: "20", lamport: 2),
        settingChanged(.defaultEstimateMinutes, to: "5", view: "work", lamport: 3),
        settingChanged(.defaultEstimateMinutes, to: nil, view: "work", lamport: 4),
      ])

    #expect(state.settings(for: ViewID("work")).defaultEstimateMinutes == 20)
    #expect(!state.isOverridden(.defaultEstimateMinutes, in: ViewID("work")))
  }

  @Test("the day start is overridden for one view alone")
  func dayStartIsOverriddenForOneViewAlone() {
    let state = LibraryState.replay(Self.base + [settingChanged(.dayStart, to: "480", view: "work", lamport: 2)])

    #expect(state.settings(for: ViewID("work")).dayStart == 480)
    #expect(state.settings(for: .default).dayStart == 540)
  }

  @Test("an override for a view that is not active is ignored")
  func overrideForAnUnknownViewIsIgnored() {
    let state = LibraryState.replay([settingChanged(.defaultEstimateMinutes, to: "5", view: "gone", lamport: 1)])

    #expect(state.globalSettings.defaultEstimateMinutes == 5)
  }
}

@Suite("When the default view is changed")
struct DefaultViewSettingReplayTests {
  @Test("the library resolves to it")
  func libraryResolvesToIt() {
    let state = LibraryState.replay([
      viewCreated("work", "Work", lamport: 1),
      settingChanged(.defaultViewID, to: "work", lamport: 2),
    ])

    #expect(state.defaultViewID == ViewID("work"))
  }

  @Test("a default view that no longer exists falls back to the built-in default view")
  func unknownDefaultViewFallsBack() {
    let state = LibraryState.replay([settingChanged(.defaultViewID, to: "gone", lamport: 1)])

    #expect(state.defaultViewID == .default)
  }
}
