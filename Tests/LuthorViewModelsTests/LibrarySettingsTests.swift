import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = [], context: ContextID = .default) -> (
  LibraryViewModel, InMemoryEventLog
) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), context: context)
  library.reload()
  return (library, log)
}

@MainActor
@Suite("When the settings view is shown")
struct SettingsNavigationTests {
  @Test("it has no project path and no task selected", .scenario("settings", "Showing the settings"))
  func showingSettingsClearsThePathAndSelection() {
    let (library, _) = makeLibrary([
      projectCreated("p1", "Move house", lamport: 1), captured("t1", "pay rent", lamport: 2),
    ])
    library.open(.project(TaskID("p1")))
    library.selection = TaskID("t1")

    library.show(.settings)

    #expect(library.section == .settings)
    #expect(library.selection == nil)
  }
}

@MainActor
@Suite("When a global setting is changed from the settings view")
struct ChangeGlobalSettingViewModelTests {
  @Test("the global settings resolve to the new value", .scenario("settings", "A global change"))
  func globalSettingsResolveToIt() {
    let (library, log) = makeLibrary([contextCreated("work", "Work", lamport: 1)])

    library.changeGlobalSetting(.defaultEstimateMinutes, to: "20")

    #expect(library.globalSettings.defaultEstimateMinutes == 20)
    #expect(log.events.last == settingChanged(.defaultEstimateMinutes, to: "20", id: "id-1", lamport: 2))
  }

  @Test("the day start changes through a dedicated action", .scenario("settings", "The day start"))
  func dayStartChangesThroughADedicatedAction() {
    let (library, log) = makeLibrary()

    library.changeGlobalDayStart(480)

    #expect(library.globalSettings.dayStart == 480)
    #expect(log.events.last == settingChanged(.dayStart, to: "480", id: "id-1", lamport: 1))
  }
}

@MainActor
@Suite("When a setting is overridden for the current context")
struct ChangeContextSettingViewModelTests {
  @Test(
    "the current context resolves to the override, and is marked overridden",
    .scenario("settings", "An override in the window"))
  func currentContextResolvesToTheOverride() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)], context: ContextID("work"))

    library.changeSettingForCurrentContext(.defaultEstimateMinutes, to: "10")

    #expect(library.contextSettings.defaultEstimateMinutes == 10)
    #expect(library.isOverriddenForCurrentContext(.defaultEstimateMinutes))
  }

  @Test("clearing the override falls back to the global value", .scenario("settings", "Clearing in the window"))
  func clearingFallsBackToTheGlobalValue() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)], context: ContextID("work"))
    library.changeGlobalSetting(.defaultEstimateMinutes, to: "20")
    library.changeSettingForCurrentContext(.defaultEstimateMinutes, to: "10")

    library.changeSettingForCurrentContext(.defaultEstimateMinutes, to: nil)

    #expect(library.contextSettings.defaultEstimateMinutes == 20)
    #expect(!library.isOverriddenForCurrentContext(.defaultEstimateMinutes))
  }

  @Test("switching context shows that context's own settings", .scenario("settings", "Another context's settings"))
  func switchingContextShowsItsOwnSettings() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)])
    library.showContext(ContextID("work"))
    library.changeSettingForCurrentContext(.defaultEstimateMinutes, to: "10")

    library.showContext(.default)

    #expect(library.contextSettings.defaultEstimateMinutes == 5)
  }
}

@MainActor
@Suite("When the default context is set from the settings view")
struct SetDefaultContextViewModelTests {
  @Test("the library resolves to it", .scenario("settings", "Library-wide settings"))
  func libraryResolvesToIt() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)])

    library.setDefaultContext(ContextID("work"))

    #expect(library.defaultContextID == ContextID("work"))
  }
}

@MainActor
@Suite("When an accent is chosen for the current context")
struct ChangeAccentViewModelTests {
  @Test(
    "the context resolves to it, and another context keeps the global accent",
    .scenario("settings", "The global accent"), .scenario("settings", "A context's accent"))
  func theContextResolvesToIt() {
    let (library, log) = makeLibrary([contextCreated("work", "Work", lamport: 1)], context: ContextID("work"))

    library.changeAccentForCurrentContext(.forest)

    #expect(library.contextSettings.themeAccent == .forest)
    #expect(library.isOverriddenForCurrentContext(.themeAccent))
    #expect(log.events.last == settingChanged(.themeAccent, to: "forest", context: "work", id: "id-1", lamport: 2))
    library.showContext(.default)
    #expect(library.contextSettings.themeAccent == .navy)
  }

  @Test("clearing it follows the global accent again", .scenario("settings", "The accent cleared"))
  func clearingFollowsTheGlobalAccent() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)], context: ContextID("work"))
    library.changeGlobalAccent(.alpine)
    library.changeAccentForCurrentContext(.forest)

    library.changeAccentForCurrentContext(nil)

    #expect(library.contextSettings.themeAccent == .alpine)
    #expect(!library.isOverriddenForCurrentContext(.themeAccent))
  }
}
