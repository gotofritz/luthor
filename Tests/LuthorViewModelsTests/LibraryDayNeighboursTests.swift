import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(_ events: [EventEnvelope]) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 0 })
  library.reload()
  library.show(.today)
  return library
}

/// Three tasks of 30 minutes on Monday, in a row from 09:00: t1 at 09:00, t2 at 09:30, t3 at 10:00.
private let threeInARow: [EventEnvelope] = [
  captured("t1", "write report", lamport: 1), estimated("t1", as: 30, lamport: 2),
  scheduled("t1", on: "2026-10-19", lamport: 3), startSet("t1", 540, on: "2026-10-19", lamport: 4),
  captured("t2", "call bank", lamport: 5), estimated("t2", as: 30, lamport: 6),
  scheduled("t2", on: "2026-10-19", lamport: 7), startSet("t2", 570, on: "2026-10-19", lamport: 8),
  captured("t3", "buy milk", lamport: 9), estimated("t3", as: 30, lamport: 10),
  scheduled("t3", on: "2026-10-19", lamport: 11), startSet("t3", 600, on: "2026-10-19", lamport: 12),
]

@MainActor
@Suite("When the neighbours of a task on the day's calendar are asked for")
struct DayNeighboursTests {
  @Test("a task in the middle has the end of the one before and the start of the one after")
  func middleTaskHasBoth() {
    let library = makeLibrary(threeInARow)

    let neighbours = library.neighbours(ofTask: TaskID("t2"))

    #expect(neighbours == DayNeighbours(previousEnd: 570, nextStart: 600))
  }

  @Test("the first task has no previous one and the last has no next one")
  func theEndsHaveOne() {
    let library = makeLibrary(threeInARow)

    #expect(library.neighbours(ofTask: TaskID("t1")) == DayNeighbours(previousEnd: nil, nextStart: 570))
    #expect(library.neighbours(ofTask: TaskID("t3")) == DayNeighbours(previousEnd: 600, nextStart: nil))
  }

  @Test("a block of untracked time counts as a neighbour")
  func aBlockCounts() {
    let library = makeLibrary(threeInARow + [blockSet("b1", "Lunch", 660, 720, on: "2026-10-19", lamport: 13)])

    #expect(library.neighbours(ofTask: TaskID("t3")) == DayNeighbours(previousEnd: 600, nextStart: 660))
    #expect(library.neighbours(ofBlock: BlockID("b1")) == DayNeighbours(previousEnd: 630, nextStart: nil))
  }

  @Test("a task that is done counts as a neighbour")
  func aDoneTaskCounts() {
    let library = makeLibrary(
      threeInARow + [completed("t1", on: "2026-10-19", lamport: 13)])

    #expect(library.neighbours(ofTask: TaskID("t2")) == DayNeighbours(previousEnd: 570, nextStart: 600))
  }

  @Test("a task that is not on the calendar has none")
  func notOnTheCalendar() {
    let library = makeLibrary(threeInARow + [captured("t9", "elsewhere", lamport: 13)])

    #expect(library.neighbours(ofTask: TaskID("t9")) == DayNeighbours(previousEnd: nil, nextStart: nil))
  }
}
