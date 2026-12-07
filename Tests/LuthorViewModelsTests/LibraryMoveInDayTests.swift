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

/// An A of 60 minutes and a B of 30, both planned for the day.
private let planned = [
  captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
  estimated("t1", as: 60, lamport: 3), scheduled("t1", on: "2026-10-19", lamport: 4),
  captured("t2", "call bank", lamport: 5), prioritized("t2", as: .important, lamport: 6),
  estimated("t2", as: 30, lamport: 7), scheduled("t2", on: "2026-10-19", lamport: 8),
]

@MainActor
@Suite("When a task is moved earlier or later on the day's calendar")
struct MoveInDayTests {
  private func starts(_ library: LibraryViewModel) -> [String: Int] {
    Dictionary(uniqueKeysWithValues: library.planSlots.map { ($0.entry.task.title, $0.start) })
  }

  @Test("moving it earlier swaps it with the task before it")
  func movingEarlierSwapsWithThePreviousTask() {
    let library = makeLibrary(planned)
    #expect(starts(library) == ["write report": 540, "call bank": 600])

    library.moveInDay(TaskID("t2"), by: -1)

    #expect(starts(library) == ["call bank": 540, "write report": 570])
  }

  @Test("moving it later swaps it with the task after it")
  func movingLaterSwapsWithTheNextTask() {
    let library = makeLibrary(planned)

    library.moveInDay(TaskID("t1"), by: 1)

    #expect(starts(library) == ["call bank": 540, "write report": 570])
  }

  @Test("the first task cannot go earlier and the last cannot go later")
  func theEndsStayWhereTheyAre() {
    let library = makeLibrary(planned)

    library.moveInDay(TaskID("t1"), by: -1)
    library.moveInDay(TaskID("t2"), by: 1)

    #expect(starts(library) == ["write report": 540, "call bank": 600])
  }

  @Test("it swaps with a block of untracked time like with a task")
  func itSwapsWithABlock() {
    let library = makeLibrary(
      planned + [blockSet("b1", "Lunch", 600, 660, on: "2026-10-19", lamport: 9)])
    #expect(starts(library) == ["write report": 540, "call bank": 660])

    library.moveInDay(TaskID("t2"), by: -1)

    #expect(starts(library) == ["write report": 540, "call bank": 600])
    #expect(library.planBlocks.map(\.start) == [630])
  }

  @Test("a block moves earlier past the task before it")
  func aBlockMovesEarlier() {
    let library = makeLibrary(
      planned + [blockSet("b1", "Lunch", 720, 780, on: "2026-10-19", lamport: 9)])

    library.moveBlockInDay(BlockID("b1"), by: -1)

    #expect(library.planBlocks.map(\.start) == [600])
    #expect(starts(library)["call bank"] == 660)
  }

  @Test("a block moves later past the task after it")
  func aBlockMovesLater() {
    let library = makeLibrary(
      planned + [blockSet("b1", "Lunch", 540, 600, on: "2026-10-19", lamport: 9)])

    library.moveBlockInDay(BlockID("b1"), by: 1)

    #expect(library.planBlocks.map(\.start) == [600])
    #expect(starts(library)["write report"] == 540)
  }
}
