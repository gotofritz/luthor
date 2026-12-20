import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

private let seriesTicked = [
  captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
  entrySet("n1", task: "s1", "morning", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
  taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 4),
  blockTicked("b1", lamport: 5),
]

private let standaloneTicked = [
  captured("p1", "write report", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4), blockTicked("b1", lamport: 5),
]

private let stepsCompleted = [
  captured("t1", "plan the trip", lamport: 1), modeSet("t1", .multiple, lamport: 2),
  entrySet("n1", task: "t1", "book flights", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
  taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 4),
  blockTicked("b1", lamport: 5), completed("t1", on: "2026-10-19", lamport: 6),
]

@MainActor
private func makeLibrary(_ events: [EventEnvelope]) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 480 })
  library.reload()
  library.show(.today)
  return library
}

@MainActor
@Suite("When the menu of a finished block offers Add Another Block")
struct AddAnotherBlockOnFinishedTests {
  @Test(
    "a ticked block of an open series offers it",
    .scenario("day-calendar", "Offered on a ticked block of an open series"))
  func anOpenSeriesOffersIt() {
    #expect(makeLibrary(seriesTicked).canAddAnotherBlock(of: TaskID("s1")))
  }

  @Test(
    "a standalone task offers it once it has no open block, and a new block is an open one",
    .scenario("day-calendar", "A standalone task"))
  func aStandaloneTaskWithNoOpenBlockOffersIt() throws {
    let library = makeLibrary(standaloneTicked)
    #expect(library.canAddAnotherBlock(of: TaskID("p1")))

    library.addAnotherBlock(of: TaskID("p1"))

    #expect(library.state.blocks(of: TaskID("p1")).filter { !$0.block.isDone }.count == 1)
    #expect(
      !makeLibrary(standaloneTicked + [completed("p1", on: "2026-10-19", lamport: 6)]).canAddAnotherBlock(
        of: TaskID("p1")))
  }

  @Test(
    "a standalone task with an open block does not offer it",
    .scenario("day-calendar", "A standalone task with an open block"))
  func aStandaloneTaskWithAnOpenBlockDoesNotOfferIt() {
    let log = standaloneTicked + [taskBlockSet("b2", task: "p1", 600, 660, on: "2026-10-19", lamport: 6)]

    #expect(!makeLibrary(log).canAddAnotherBlock(of: TaskID("p1")))
  }

  @Test(
    "a completed task in steps does not offer it",
    .scenario("day-calendar", "A completed task"))
  func aCompletedTaskDoesNotOfferIt() {
    #expect(!makeLibrary(stepsCompleted).canAddAnotherBlock(of: TaskID("t1")))
  }
}
