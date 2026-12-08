import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given several contexts, when each is given its own accent")
struct ThemeFlowTests {
  @Test("the window takes the accent of the context shown, and it survives a restart")
  func windowTakesTheAccentOfTheContextShown() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createContext("Work")

    library.changeGlobalAccent(.alpine)
    library.showContext(work)
    library.changeAccentForCurrentContext(.plum)

    #expect(library.contextSettings.themeAccent == .plum)
    library.showContext(.default)
    #expect(library.contextSettings.themeAccent == .alpine)

    let restarted = launchApp(on: dir.file("events.jsonl"), context: work)
    #expect(restarted.contextSettings.themeAccent == .plum)
  }

  @Test("a context's accent is set from the settings place without leaving the context shown")
  func accentIsSetFromTheSettingsPlace() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createContext("Work")
    library.showContext(.default)

    library.editContext(work)
    library.changeAccent(.forest, for: work)

    #expect(library.section == .settings)
    #expect(library.currentContext == .default)
    #expect(library.contextSettings.themeAccent == .navy)
    library.showContext(work)
    #expect(library.contextSettings.themeAccent == .forest)
  }
}
