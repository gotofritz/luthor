import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given the settings view, when planning numbers are set")
struct SettingsFlowTests {
  @Test(
    "a global number applies everywhere, and a context can override it",
    .scenario("settings", "Global applies, a context overrides"))
  func globalAppliesEverywhereAndAContextCanOverrideIt() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createContext("Work")

    library.show(.settings)
    library.changeGlobalSetting(.defaultEstimateMinutes, to: "25")
    library.showContext(work)
    library.changeSettingForCurrentContext(.defaultEstimateMinutes, to: "10")

    #expect(library.contextSettings.defaultEstimateMinutes == 10)
    library.showContext(.default)
    #expect(library.contextSettings.defaultEstimateMinutes == 25)
  }
}
