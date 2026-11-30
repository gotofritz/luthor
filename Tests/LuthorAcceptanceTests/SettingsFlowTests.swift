import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given the settings place, when planning numbers are set")
struct SettingsFlowTests {
  @Test("a global number applies everywhere, and a view can override it")
  func globalAppliesEverywhereAndAViewCanOverrideIt() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createView("Work")

    library.show(.settings)
    library.changeGlobalSetting(.defaultEstimateMinutes, to: "25")
    library.showView(work)
    library.changeSettingForCurrentView(.defaultEstimateMinutes, to: "10")

    #expect(library.viewSettings.defaultEstimateMinutes == 10)
    library.showView(.default)
    #expect(library.viewSettings.defaultEstimateMinutes == 25)
  }
}
