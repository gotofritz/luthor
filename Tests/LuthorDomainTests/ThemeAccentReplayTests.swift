import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When no accent has ever been chosen")
struct DefaultThemeAccentTests {
  @Test("every context resolves to the built-in accent")
  func everyContextResolvesToTheBuiltInAccent() {
    let state = LibraryState.replay([contextCreated("work", "Work", lamport: 1)])

    #expect(state.settings(for: .default).themeAccent == .navy)
    #expect(state.settings(for: ContextID("work")).themeAccent == .navy)
    #expect(state.globalSettings.themeAccent == .navy)
  }
}

@Suite("When an accent is chosen")
struct ThemeAccentReplayTests {
  static let base = [contextCreated("work", "Work", lamport: 1)]

  @Test("a global accent applies to every context", arguments: ThemeAccent.allCases)
  func globalAccentAppliesToEveryContext(accent: ThemeAccent) {
    let state = LibraryState.replay(
      Self.base + [settingChanged(.themeAccent, to: accent.rawValue, lamport: 2)])

    #expect(state.settings(for: .default).themeAccent == accent)
    #expect(state.settings(for: ContextID("work")).themeAccent == accent)
  }

  @Test("red and sunflower are accents to choose", arguments: ["red", "sunflower"])
  func redAndSunflowerAreKnown(name: String) {
    let state = LibraryState.replay([settingChanged(.themeAccent, to: name, lamport: 1)])

    #expect(state.globalSettings.themeAccent.rawValue == name)
  }

  @Test("a context's own accent wins over the global one, and only for that context")
  func contextAccentWinsOverTheGlobalOne() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.themeAccent, to: "alpine", lamport: 2),
        settingChanged(.themeAccent, to: "plum", context: "work", lamport: 3),
      ])

    #expect(state.settings(for: ContextID("work")).themeAccent == .plum)
    #expect(state.settings(for: .default).themeAccent == .alpine)
    #expect(state.isOverridden(.themeAccent, in: ContextID("work")))
  }

  @Test("clearing a context's accent falls back to the global one")
  func clearingFallsBackToTheGlobalAccent() {
    let state = LibraryState.replay(
      Self.base + [
        settingChanged(.themeAccent, to: "alpine", lamport: 2),
        settingChanged(.themeAccent, to: "plum", context: "work", lamport: 3),
        settingChanged(.themeAccent, to: nil, context: "work", lamport: 4),
      ])

    #expect(state.settings(for: ContextID("work")).themeAccent == .alpine)
  }

  @Test("an accent this build does not know is ignored, as an unparsable number is")
  func unknownAccentIsIgnored() {
    let state = LibraryState.replay([settingChanged(.themeAccent, to: "chartreuse", lamport: 1)])

    #expect(state.globalSettings.themeAccent == .navy)
  }
}
