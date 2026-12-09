import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeToday(_ events: [EventEnvelope] = []) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { monday })
  library.reload()
  library.show(.today)
  return (library, log)
}

/// A task planned for Monday from 10:00 to 11:00.
private let morningTask = [
  captured("t1", "write report", lamport: 1), scheduled("t1", on: "2026-10-19", lamport: 2),
  estimated("t1", as: 60, lamport: 3), startSet("t1", 600, on: "2026-10-19", lamport: 4),
]

@MainActor
@Suite("When a span is drawn on an empty part of the day's hour grid")
struct DrawTaskTests {
  @Test("a new task is begun, planned for the day shown with the span as its estimate, and nothing is written yet")
  func aNewTaskIsBegun() {
    let (library, log) = makeToday(morningTask)

    let begun = library.addTaskDrawn(between: 720, and: 780)

    #expect(begun)
    #expect(library.newItem?.kind == .task)
    #expect(library.newItem?.parentID == nil)
    #expect(library.newItem?.card.scheduled == monday)
    #expect(library.newItem?.card.estimate == 60)
    #expect(library.newItem?.startMinute == 720)
    #expect(log.events == morningTask)
  }

  @Test("drawing upwards makes the higher end the start")
  func drawingUpwardsMakesTheHigherEndTheStart() {
    let (library, _) = makeToday()

    library.addTaskDrawn(between: 780, and: 720)

    #expect(library.newItem?.startMinute == 720)
    #expect(library.newItem?.card.estimate == 60)
  }

  @Test("both ends snap to the nearest five minutes")
  func bothEndsSnapToFiveMinutes() {
    let (library, _) = makeToday()

    library.addTaskDrawn(between: 722, and: 748)

    #expect(library.newItem?.startMinute == 720)
    #expect(library.newItem?.card.estimate == 30)
  }

  @Test("a span that reaches the end of the day stops there")
  func aSpanStopsAtTheEndOfTheDay() {
    let (library, _) = makeToday()
    let limit = library.dayLimit

    library.addTaskDrawn(between: limit - 30, and: limit + 90)

    #expect(library.newItem?.startMinute == limit - 30)
    #expect(library.newItem?.card.estimate == 30)
  }

  @Test("a click that does not move creates nothing")
  func aClickCreatesNothing() {
    let (library, _) = makeToday()

    #expect(library.addTaskDrawn(between: 720, and: 720) == false)
    #expect(library.addTaskDrawn(between: 720, and: 722) == false)
    #expect(library.newItem == nil)
  }

  @Test("a span that starts in a task is refused")
  func aSpanStartingInATaskIsRefused() {
    let (library, _) = makeToday(morningTask)

    #expect(library.addTaskDrawn(between: 630, and: 720) == false)
    #expect(library.newItem == nil)
  }

  @Test("a span that ends in a task is refused")
  func aSpanEndingInATaskIsRefused() {
    let (library, _) = makeToday(morningTask)

    #expect(library.addTaskDrawn(between: 540, and: 630) == false)
    #expect(library.newItem == nil)
  }

  @Test("a span that covers a task is refused")
  func aSpanCoveringATaskIsRefused() {
    let (library, _) = makeToday(morningTask)

    #expect(library.addTaskDrawn(between: 540, and: 720) == false)
    #expect(library.newItem == nil)
  }

  @Test("a span that touches a task at its edge is accepted")
  func aSpanTouchingATaskIsAccepted() {
    let (library, _) = makeToday(morningTask)

    #expect(library.addTaskDrawn(between: 540, and: 600))
    #expect(library.addTaskDrawn(between: 660, and: 720))
  }

  @Test("a span that overlaps a block of untracked time is refused")
  func aSpanOverlappingABlockIsRefused() {
    let (library, _) = makeToday([blockSet("b1", "lunch", 720, 780, on: "2026-10-19")])

    #expect(library.addTaskDrawn(between: 700, and: 730) == false)
    #expect(library.newItem == nil)
  }

  @Test("a span that overlaps a done task is refused")
  func aSpanOverlappingADoneTaskIsRefused() {
    let (library, _) = makeToday(
      morningTask + [completed("t1", on: "2026-10-19", lamport: 5)])

    #expect(library.addTaskDrawn(between: 630, and: 720) == false)
  }

  @Test("a task begun before is dropped for the new one")
  func aTaskBegunBeforeIsDropped() throws {
    let (library, _) = makeToday()
    library.addTaskDrawn(between: 720, and: 780)
    library.setNewItemTitle("half typed")
    let first = try #require(library.newItem?.number)

    library.addTaskDrawn(between: 840, and: 870)

    #expect(library.newItem?.card.title == "")
    #expect(try #require(library.newItem?.number) != first)
    #expect(library.newItem?.startMinute == 840)
  }

  @Test("the plus button's task afterwards starts at no time of its own")
  func thePlusButtonStartsAtNoTime() {
    let (library, _) = makeToday()
    library.addTaskDrawn(between: 720, and: 780)

    library.addTaskOnShownDay()

    #expect(library.newItem?.startMinute == nil)
  }

  @Test("the span shown while drawing is the snapped one, and says whether it is free")
  func theSpanShownWhileDrawing() {
    let (library, _) = makeToday(morningTask)

    #expect(library.drawnSpan(between: 722, and: 748)?.start == 720)
    #expect(library.drawnSpan(between: 722, and: 748)?.end == 750)
    #expect(library.drawnSpan(between: 722, and: 748)?.isFree == true)
    #expect(library.drawnSpan(between: 570, and: 630)?.isFree == false)
    #expect(library.drawnSpan(between: 720, and: 721) == nil)
  }
}

@MainActor
@Suite("When a drawn task is kept with OK")
struct SaveDrawnTaskTests {
  @Test("it is planned for the day at the start drawn, as long as the span")
  func itIsPlannedAtTheStartDrawn() throws {
    let (library, _) = makeToday()
    library.addTaskDrawn(between: 840, and: 900)
    library.setNewItemTitle("call bank")
    let card = try #require(library.newItem?.card)

    library.saveNewItem(card)

    let slot = try #require(library.planSlots.first)
    #expect(slot.entry.task.title == "call bank")
    #expect(slot.start == 840)
    #expect(slot.end == 900)
    #expect(library.newItem == nil)
  }

  @Test("on another day it keeps the start drawn too")
  func onAnotherDayItKeepsTheStart() throws {
    let (library, _) = makeToday()
    library.showNextDay()
    library.addTaskDrawn(between: 600, and: 645)
    library.setNewItemTitle("review notes")
    let card = try #require(library.newItem?.card)

    library.saveNewItem(card)

    let slot = try #require(library.planSlots.first)
    #expect(slot.start == 600)
    #expect(slot.end == 645)
  }

  @Test("changing the estimate on the card keeps the start")
  func changingTheEstimateKeepsTheStart() throws {
    let (library, _) = makeToday()
    library.addTaskDrawn(between: 840, and: 900)
    library.setNewItemTitle("call bank")
    library.setNewItemEstimate(30)
    let card = try #require(library.newItem?.card)

    library.saveNewItem(card)

    let slot = try #require(library.planSlots.first)
    #expect(slot.start == 840)
    #expect(slot.end == 870)
  }

  @Test("cancelling writes nothing")
  func cancellingWritesNothing() {
    let (library, log) = makeToday()
    library.addTaskDrawn(between: 840, and: 900)

    library.cancelNewItem()

    #expect(library.newItem == nil)
    #expect(log.events.isEmpty)
  }
}
