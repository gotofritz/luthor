import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Observation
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
@Suite("When another context's settings are changed from the settings view")
struct ChangeSettingsOfAnotherContextTests {
  static let work = ContextID("work")
  static let events = [contextCreated("work", "Work", lamport: 1)]

  @Test(
    "its accent changes and the context shown keeps its own", .scenario("settings", "The accent of the context shown"))
  func itsAccentChangesAndTheContextShownKeepsItsOwn() {
    let (library, log) = makeLibrary(Self.events)

    library.changeAccent(.plum, for: Self.work)

    #expect(library.settings(of: Self.work).themeAccent == .plum)
    #expect(library.contextSettings.themeAccent == .navy)
    #expect(library.isOverridden(.themeAccent, in: Self.work))
    #expect(log.events.last == settingChanged(.themeAccent, to: "plum", context: "work", id: "id-1", lamport: 2))
  }

  @Test("clearing its accent follows the global one again", .scenario("settings", "The accent cleared"))
  func clearingItsAccentFollowsTheGlobalOne() {
    let (library, _) = makeLibrary(Self.events)
    library.changeGlobalAccent(.alpine)
    library.changeAccent(.plum, for: Self.work)

    library.changeAccent(nil, for: Self.work)

    #expect(library.settings(of: Self.work).themeAccent == .alpine)
    #expect(!library.isOverridden(.themeAccent, in: Self.work))
  }

  @Test("its day start changes for it alone", .scenario("settings", "The day start of one context"))
  func itsDayStartChangesForItAlone() {
    let (library, _) = makeLibrary(Self.events)

    library.changeSetting(.dayStart, to: "480", for: Self.work)

    #expect(library.settings(of: Self.work).dayStart == 480)
    #expect(library.contextSettings.dayStart == 540)
  }

  @Test(
    "the context shown sees the change when it is the one changed", .scenario("settings", "The context shown sees it"))
  func theContextShownSeesTheChange() {
    let (library, _) = makeLibrary(Self.events)

    library.changeAccent(.forest, for: .default)

    #expect(library.contextSettings.themeAccent == .forest)
  }
}

@MainActor
@Suite("When a context is edited from the context switcher")
struct EditContextTests {
  @Test(
    "the settings view opens on that context, and the context shown does not change",
    .scenario("settings", "Opening on a context"))
  func theSettingsViewOpensOnThatContext() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)])

    library.editContext(ContextID("work"))

    #expect(library.section == .settings)
    #expect(library.contextBeingEdited == ContextID("work"))
    #expect(library.currentContext == .default)
  }

  @Test("with none picked, the context shown is the one edited", .scenario("settings", "No context picked"))
  func withNonePickedTheContextShownIsEdited() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)], context: ContextID("work"))

    #expect(library.contextBeingEdited == nil)
    #expect(library.contextEdited == ContextID("work"))
  }

  @Test(
    "opening the settings view the usual way edits the context shown again",
    .scenario("settings", "Opened the usual way"))
  func openingSettingsTheUsualWayEditsTheContextShown() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)])
    library.editContext(ContextID("work"))

    library.show(.inbox)
    library.show(.settings)

    #expect(library.contextBeingEdited == nil)
    #expect(library.contextEdited == .default)
  }
}

/// Set from the observer's `@Sendable` callback, which runs on the thread that made the change.
private final class Flag: @unchecked Sendable {
  var isSet = false
}

@MainActor
@Suite("When a screen shows the settings of a context")
struct ObserveContextSettingsTests {
  static let work = ContextID("work")

  @Test("it is told when another context's accent changes", .scenario("settings", "Another context's accent"))
  func itIsToldWhenAnotherContextsAccentChanges() {
    let (library, _) = makeLibrary([contextCreated("work", "Work", lamport: 1)])
    let told = Flag()
    withObservationTracking {
      _ = library.settings(of: Self.work)
      _ = library.isOverridden(.themeAccent, in: Self.work)
    } onChange: {
      told.isSet = true
    }

    library.changeAccent(.plum, for: Self.work)

    #expect(told.isSet)
  }

  @Test(
    "it is told when the context shown has a setting overridden",
    .scenario("settings", "An override in the context shown"))
  func itIsToldWhenTheContextShownHasASettingOverridden() {
    let (library, _) = makeLibrary()
    let told = Flag()
    withObservationTracking {
      _ = library.isOverridden(.defaultEstimateMinutes, in: .default)
    } onChange: {
      told.isSet = true
    }

    library.changeSetting(.defaultEstimateMinutes, to: "10", for: .default)

    #expect(told.isSet)
  }
}
