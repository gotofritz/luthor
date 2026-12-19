import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")

@Suite("When no tip has ever been written")
struct DefaultTipTests {
  @Test(
    "the list holds the tip that explains tips, and none is shown until one is picked",
    .scenario("tips", "The welcome tip"))
  func theListHoldsTheWelcomeTip() {
    let state = LibraryState.replay([])

    #expect(state.tips.map(\.id) == [TipID.welcome])
    #expect(state.tips.first?.text.contains("Settings") == true)
    #expect(state.tip(on: monday) == nil)
  }

  @Test("tips are on", .scenario("tips", "Tips are on"))
  func tipsAreOn() {
    #expect(LibraryState.replay([]).tipsEnabled)
  }

  @Test("a tip written goes after the welcome tip, which stays until it is removed", .scenario("tips", "A tip written"))
  func writingOneKeepsTheWelcomeTip() {
    let written = LibraryState.replay([tipSet("a", "Breathe")])
    let removed = LibraryState.replay([tipSet("a", "Breathe"), tipRemoved("welcome"), tipRemoved("a", lamport: 10)])

    #expect(written.tips.map(\.id) == [TipID.welcome, TipID("a")])
    #expect(removed.tips.isEmpty)
    #expect(removed.tip(on: monday) == nil)
  }

  @Test("showing the welcome tip keeps it in the list with the day", .scenario("tips", "Showing the welcome tip"))
  func showingTheWelcomeTipKeepsIt() {
    let state = LibraryState.replay([tipShown("welcome", on: "2026-10-19")])

    #expect(state.tips.map(\.id) == [TipID.welcome])
    #expect(state.tips.first?.lastShown == monday)
  }
}

@Suite("When tips are written")
struct TipReplayTests {
  private let three = [
    tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2),
    tipSet("c", "Three", lamport: 3),
  ]

  @Test(
    "they list in the order they were first written, and writing one again changes its text only",
    .scenario("tips", "Order"))
  func theyListInOrder() {
    let state = LibraryState.replay(three + [tipSet("a", "Uno", lamport: 4)])

    #expect(state.tips.map(\.text) == ["Uno", "Two", "Three"])
  }

  @Test("a tip that has not been shown has no day", .scenario("tips", "Never shown"))
  func anUnshownTipHasNoDay() {
    #expect(LibraryState.replay(three).tips.allSatisfy { $0.lastShown == nil })
  }

  @Test("showing a tip records the day, and a tip that does not exist is ignored", .scenario("tips", "Shown"))
  func showingRecordsTheDay() {
    let state = LibraryState.replay(three + [tipShown("b", on: "2026-10-19"), tipShown("zzz", on: "2026-10-19")])

    #expect(state.tips.map(\.lastShown) == [nil, monday, nil])
  }

  @Test("rewriting a tip keeps the day it was shown", .scenario("tips", "Rewritten"))
  func rewritingKeepsTheDay() {
    let state = LibraryState.replay(three + [tipShown("b", on: "2026-10-19"), tipSet("b", "Deux", lamport: 6)])

    #expect(state.tips[1].lastShown == monday)
  }

  @Test("removing a tip takes it out, and removing one that does not exist is ignored", .scenario("tips", "Removed"))
  func removing() {
    let state = LibraryState.replay(three + [tipRemoved("b"), tipRemoved("zzz")])

    #expect(state.tips.map(\.id.rawValue) == ["a", "c"])
  }

  @Test("the same events in any order replay to the same tips", .scenario("tips", "Arrival order"))
  func replayDoesNotDependOnArrival() {
    let events = three + [tipShown("a", on: "2026-10-19", lamport: 5), tipSet("c", "Drei", lamport: 6)]

    #expect(LibraryState.replay(events.reversed()) == LibraryState.replay(events))
  }
}

@Suite("When the tip of a day is looked up")
struct TipPickTests {
  private let three = [
    tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2),
    tipSet("c", "Three", lamport: 3),
  ]

  @Test("it is the tip shown that day, and none before one is", .scenario("tips", "The tip shown that day"))
  func itIsTheOneShownThatDay() {
    #expect(LibraryState.replay(three).tip(on: monday) == nil)
    #expect(LibraryState.replay(three + [tipShown("b", on: "2026-10-19")]).tip(on: monday)?.id == TipID("b"))
    #expect(LibraryState.replay(three + [tipShown("b", on: "2026-10-18")]).tip(on: monday) == nil)
  }

  @Test("it is none while tips are off", .scenario("tips", "Tips off"))
  func noneWhileOff() {
    let off = settingChanged(.tipsEnabled, to: "0", lamport: 4)
    let state = LibraryState.replay(three + [tipShown("a", on: "2026-10-19"), off])

    #expect(state.tip(on: monday) == nil)
    #expect(!state.tipsEnabled)
  }

  @Test("it is none on a day it was dismissed, and a tip shown the next day shows", .scenario("tips", "Dismissed"))
  func noneOnADayDismissed() {
    let dismissed = settingChanged(.tipDismissedOn, to: "2026-10-19", lamport: 4)
    let state = LibraryState.replay(three + [tipShown("a", on: "2026-10-19"), dismissed])

    #expect(state.tip(on: monday) == nil)
    #expect(
      LibraryState.replay(three + [tipShown("b", on: "2026-10-20"), dismissed]).tip(on: date("2026-10-20"))?.id
        == TipID("b"))
  }

  @Test("rewinding clears the day of every tip but the one kept", .scenario("tips", "Rewinding"))
  func rewinding() {
    let state = LibraryState.replay(
      three + [
        tipShown("a", on: "2026-10-16", lamport: 4), tipShown("b", on: "2026-10-17", lamport: 5),
        tipShown("c", on: "2026-10-18", lamport: 6), tipsRewound(keeping: "c", lamport: 7),
      ])

    #expect(state.tips.map(\.lastShown) == [nil, nil, date("2026-10-18")])
  }

  @Test("the same events in any order replay to the same tips", .scenario("tips", "Another order"))
  func replayDoesNotDependOnArrival() {
    let events =
      three + [
        tipShown("a", on: "2026-10-16", lamport: 4), tipsRewound(keeping: "a", lamport: 5),
        tipShown("b", on: "2026-10-17", lamport: 6),
      ]

    #expect(LibraryState.replay(events.reversed()) == LibraryState.replay(events))
  }
}

@Suite("When tips are changed by command")
struct TipCommandTests {
  @Test("adding writes one TipSet with a new ID, and a blank tip is refused", .scenario("tips", "Adding"))
  func adding() throws {
    let events = try makeCommands().addTip("  Breathe  ", log: [])

    #expect(events.count == 1)
    #expect(LibraryState.replay(events).tips.map(\.text).last == "Breathe")
    #expect(throws: CommandError.blankTip) { try makeCommands().addTip("   ", log: []) }
  }

  @Test(
    "adding to the default list keeps the welcome tip in front of the new one",
    .scenario("tips", "Adding keeps the welcome tip"))
  func addingKeepsTheWelcomeTip() throws {
    let events = try makeCommands().addTip("Breathe", log: [])

    #expect(LibraryState.replay(events).tips.map(\.text).last == "Breathe")
    #expect(LibraryState.replay(events).tips.first?.id == .welcome)
  }

  @Test(
    "editing writes a TipSet for that tip, and an unknown tip or a blank text is refused", .scenario("tips", "Editing"))
  func editing() throws {
    let log = [tipRemoved("welcome", lamport: 0), tipSet("a", "One")]
    let events = try makeCommands().editTip(TipID("a"), text: "Uno", log: log)

    #expect(LibraryState.replay(log + events).tips.map(\.text) == ["Uno"])
    #expect(throws: CommandError.blankTip) { try makeCommands().editTip(TipID("a"), text: " ", log: log) }
    #expect(throws: CommandError.noTip(TipID("zzz"))) {
      try makeCommands().editTip(TipID("zzz"), text: "x", log: log)
    }
  }

  @Test("removing writes one TipRemoved, and an unknown tip is refused", .scenario("tips", "Removing"))
  func removing() throws {
    let log = [tipRemoved("welcome", lamport: 0), tipSet("a", "One")]
    let events = try makeCommands().removeTip(TipID("a"), log: log)

    #expect(LibraryState.replay(log + events).tips.isEmpty)
    #expect(throws: CommandError.noTip(TipID("zzz"))) { try makeCommands().removeTip(TipID("zzz"), log: log) }
  }

  @Test(
    "showing picks at random among the tips never shown, and writes one TipShown, once", .scenario("tips", "Showing"))
  func showing() throws {
    let log = [tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2)]
    let events = try makeCommands().showTip(on: monday, choosing: { _ in 1 }, log: log)

    #expect(events.map(\.payload) == [tipShown("b", on: "2026-10-19").payload])
    #expect(try makeCommands().showTip(on: monday, choosing: { _ in 0 }, log: log + events).isEmpty)
  }

  @Test("the pick is among the tips with no day, given how many there are", .scenario("tips", "The pick"))
  func pickAmongThoseNeverShown() throws {
    let log = [
      tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2),
      tipSet("c", "Three", lamport: 3), tipShown("a", on: "2026-10-18", lamport: 4),
    ]
    var counts: [Int] = []
    let events = try makeCommands().showTip(
      on: monday,
      choosing: {
        counts.append($0); return 1
      }, log: log)

    #expect(counts == [2])
    #expect(events.map(\.payload) == [tipShown("c", on: "2026-10-19").payload])
  }

  @Test(
    "when every tip has been shown, all but the last shown are rewound before the pick", .scenario("tips", "All shown"))
  func rewindsWhenAllShown() throws {
    let log = [
      tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2),
      tipSet("c", "Three", lamport: 3), tipShown("c", on: "2026-10-16", lamport: 4),
      tipShown("a", on: "2026-10-17", lamport: 5), tipShown("b", on: "2026-10-18", lamport: 6),
    ]
    var counts: [Int] = []
    let events = try makeCommands().showTip(
      on: monday,
      choosing: {
        counts.append($0); return 0
      }, log: log)

    #expect(counts == [2])
    #expect(events.map(\.payload) == [tipsRewound(keeping: "b").payload, tipShown("a", on: "2026-10-19").payload])
    #expect(LibraryState.replay(log + events).tips.map(\.lastShown) == [monday, date("2026-10-18"), nil])
  }

  @Test("a list of one tip shows that tip again", .scenario("tips", "One tip"))
  func oneTipShowsAgain() throws {
    let log = [
      tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipShown("a", on: "2026-10-18", lamport: 2),
    ]
    let events = try makeCommands().showTip(on: monday, choosing: { $0 - 1 }, log: log)

    #expect(LibraryState.replay(log + events).tip(on: monday)?.id == TipID("a"))
  }

  @Test("a pick outside the range is brought into it", .scenario("tips", "A pick out of range"))
  func outOfRangePick() throws {
    let log = [tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1), tipSet("b", "Two", lamport: 2)]
    let events = try makeCommands().showTip(on: monday, choosing: { _ in 99 }, log: log)

    #expect(events.map(\.payload) == [tipShown("b", on: "2026-10-19").payload])
  }

  @Test(
    "showing writes nothing while tips are off, the list is empty or the day was dismissed",
    .scenario("tips", "Nothing to show"))
  func showingWhileOff() throws {
    let off = [tipSet("a", "One"), settingChanged(.tipsEnabled, to: "0", lamport: 2)]
    let dismissed = [tipSet("a", "One"), settingChanged(.tipDismissedOn, to: "2026-10-19", lamport: 2)]

    #expect(try makeCommands().showTip(on: monday, choosing: { _ in 0 }, log: off).isEmpty)
    #expect(try makeCommands().showTip(on: monday, choosing: { _ in 0 }, log: [tipRemoved("welcome")]).isEmpty)
    #expect(try makeCommands().showTip(on: monday, choosing: { _ in 0 }, log: dismissed).isEmpty)
  }

  @Test("dismissing sets the day, and a day already dismissed writes nothing", .scenario("tips", "Dismissing"))
  func dismissing() throws {
    let events = try makeCommands().dismissTip(on: monday, log: [])

    #expect(LibraryState.replay(events).tip(on: monday) == nil)
    #expect(try makeCommands().dismissTip(on: monday, log: events).isEmpty)
  }

  @Test("tips cannot be taken back with Undo", .scenario("tips", "Not undoable"))
  func notUndoable() {
    let state = LibraryState.replay([tipSet("a", "One")])

    #expect(state.undoStep(for: [tipRemoved("a").payload]) == nil)
  }

  @Test("tips are not part of an export, so a compaction carries them over", .scenario("tips", "Kept in a compaction"))
  func beyondTheExport() {
    #expect(tipSet("a", "One").payload.isBeyondExport)
    #expect(tipShown("a", on: "2026-10-19").payload.isBeyondExport)
    #expect(tipRemoved("a").payload.isBeyondExport)
    #expect(tipsRewound(keeping: "a").payload.isBeyondExport)
  }
}

@Suite("When tips are imported from text")
struct TipImportTests {
  private let log = [tipRemoved("welcome", lamport: 0), tipSet("a", "One", lamport: 1)]

  @Test("appending adds a tip for each non-blank line, trimmed, after the ones there", .scenario("tips", "Appending"))
  func appending() throws {
    let events = try makeCommands().importTips("  Two \n\n\nThree\n", replacing: false, log: log)

    #expect(LibraryState.replay(log + events).tips.map(\.text) == ["One", "Two", "Three"])
  }

  @Test(
    "appending skips a line a tip already has, and a line repeated in the text", .scenario("tips", "Duplicates skipped")
  )
  func appendingSkipsDuplicates() throws {
    let events = try makeCommands().importTips("One\nTwo\nTwo", replacing: false, log: log)

    #expect(LibraryState.replay(log + events).tips.map(\.text) == ["One", "Two"])
  }

  @Test("replacing removes the tips there and adds the lines", .scenario("tips", "Replacing"))
  func replacing() throws {
    let events = try makeCommands().importTips("Two\nThree", replacing: true, log: log)

    #expect(LibraryState.replay(log + events).tips.map(\.text) == ["Two", "Three"])
  }

  @Test("text with no line changes nothing, even when replacing", .scenario("tips", "No lines"))
  func noLines() throws {
    #expect(try makeCommands().importTips(" \n\n", replacing: true, log: log).isEmpty)
    #expect(try makeCommands().importTips("", replacing: false, log: log).isEmpty)
  }

  @Test("lines ending in carriage returns are read as lines", .scenario("tips", "Windows line ends"))
  func windowsLineEnds() throws {
    let events = try makeCommands().importTips("Two\r\nThree\r\n", replacing: true, log: log)

    #expect(LibraryState.replay(log + events).tips.map(\.text) == ["Two", "Three"])
  }
}
