import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
private final class Clock {
  var day = date("2026-10-19")
}

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = [], clock: Clock = Clock()) -> (LibraryViewModel, InMemoryEventLog)
{
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { clock.day })
  library.reload()
  library.pickTip = { _ in 0 }
  return (library, log)
}

private let two = [
  tipRemoved("welcome", lamport: 1), tipSet("a", "One", lamport: 2), tipSet("b", "Two", lamport: 3),
]

@MainActor
@Suite("When the header shows the tip of the day")
struct LibraryTipHeaderTests {
  @Test(
    "a library with no tips shows the welcome tip once the day's tip is picked",
    .scenario("tips", "The welcome tip shows"))
  func theWelcomeTipShows() {
    let (library, _) = makeLibrary()
    #expect(library.tip == nil)

    library.showTodaysTip()

    #expect(library.tip?.id == .welcome)
  }

  @Test("showing it writes the day it was shown, once", .scenario("tips", "The day is written"))
  func showingWritesTheDay() {
    let (library, log) = makeLibrary(two)

    library.showTodaysTip()
    library.showTodaysTip()

    #expect(log.events.suffix(1).map(\.payload) == [tipShown("a", on: "2026-10-19").payload])
    #expect(log.events.count == two.count + 1)
    #expect(library.tip?.id == TipID("a"))
  }

  @Test(
    "the next day shows the next tip, and the one after the last shows the first again",
    .scenario("tips", "The next day"))
  func theNextDayShowsTheNext() {
    let clock = Clock()
    let (library, _) = makeLibrary(two, clock: clock)
    library.showTodaysTip()
    clock.day = date("2026-10-20")
    library.reload()
    library.showTodaysTip()
    #expect(library.tip?.id == TipID("b"))

    clock.day = date("2026-10-21")
    library.reload()
    library.showTodaysTip()
    #expect(library.tip?.id == TipID("a"))
  }

  @Test("the pick is random among the tips never shown", .scenario("tips", "The last pick decides"))
  func theLastPickDecides() {
    let (library, _) = makeLibrary(two)
    library.pickTip = { $0 - 1 }

    library.showTodaysTip()

    #expect(library.tip?.id == TipID("b"))
  }

  @Test(
    "previewing a tip shows it in the header, writes nothing and leaves the day's tip alone",
    .scenario("tips", "Previewing"))
  func previewing() {
    let (library, log) = makeLibrary(two)
    library.showTodaysTip()
    let written = log.events.count

    library.previewTip(TipID("b"))

    #expect(library.headerTip?.id == TipID("b"))
    #expect(library.tip?.id == TipID("a"))
    #expect(log.events.count == written)
  }

  @Test(
    "clicking a preview ends it without hiding the day's tip, and a second click hides that",
    .scenario("tips", "Clicking a preview"))
  func clickingAPreview() {
    let (library, _) = makeLibrary(two)
    library.showTodaysTip()
    library.previewTip(TipID("b"))

    library.dismissTip()
    #expect(library.headerTip?.id == TipID("a"))

    library.dismissTip()
    #expect(library.headerTip == nil)
  }

  @Test("a preview of a tip that is removed goes", .scenario("tips", "A removed preview"))
  func removedPreview() {
    let (library, _) = makeLibrary(two)
    library.previewTip(TipID("b"))

    library.removeTip(TipID("b"))

    #expect(library.headerTip == nil)
  }

  @Test("clicking it hides it for the day, and it is not kept for Undo", .scenario("tips", "Dismissed for the day"))
  func dismissingHidesItForTheDay() {
    let (library, _) = makeLibrary(two)
    library.showTodaysTip()

    library.dismissTip()

    #expect(library.tip == nil)
    #expect(!library.canUndo)
  }

  @Test(
    "a tip dismissed on one Mac is hidden on another one reading the same log",
    .scenario("tips", "Dismissed on another Mac"))
  func dismissedElsewhere() {
    let (library, log) = makeLibrary(two)
    library.showTodaysTip()
    library.dismissTip()

    let (other, _) = makeLibrary(log.events)

    #expect(other.tip == nil)
  }

  @Test("turning tips off hides it, and nothing is recorded as shown", .scenario("tips", "Turned off"))
  func offHidesIt() {
    let (library, log) = makeLibrary(two)

    library.setTipsEnabled(false)
    library.showTodaysTip()

    #expect(!library.tipsEnabled)
    #expect(library.tip == nil)
    #expect(!log.events.contains { if case .tipShown = $0.payload { true } else { false } })
  }
}

@MainActor
@Suite("When the tips are edited in Settings")
struct LibraryTipEditingTests {
  @Test(
    "a tip added shows in the list, one edited changes its text, one removed leaves it",
    .scenario("tips", "Editing in the window"))
  func addEditRemove() {
    let (library, _) = makeLibrary(two)

    library.addTip("Three")
    #expect(library.tips.map(\.text) == ["One", "Two", "Three"])

    library.editTip(TipID("a"), text: "Uno")
    #expect(library.tips.map(\.text) == ["Uno", "Two", "Three"])

    library.removeTip(TipID("b"))
    #expect(library.tips.map(\.text) == ["Uno", "Three"])
  }

  @Test("a blank tip is not added", .scenario("tips", "A blank tip in the window"))
  func aBlankTipIsNotAdded() {
    let (library, log) = makeLibrary(two)

    library.addTip("  ")

    #expect(log.events.count == two.count)
  }
}

@MainActor
@Suite("When tips are imported from a text file")
struct LibraryTipImportTests {
  @Test(
    "appending keeps the tips and adds the lines; replacing swaps them",
    .scenario("tips", "Appending and replacing in the window"))
  func appendAndReplace() {
    let (library, _) = makeLibrary(two)

    library.importTips("Three\nFour", replacing: false)
    #expect(library.tips.map(\.text) == ["One", "Two", "Three", "Four"])

    library.importTips("Five", replacing: true)
    #expect(library.tips.map(\.text) == ["Five"])
  }
}
