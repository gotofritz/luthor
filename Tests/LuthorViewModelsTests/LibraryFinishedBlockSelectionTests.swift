import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

/// "write report" (60m) has a block 09:00-10:00 on Monday and is completed.
private let completedStandalone = [
  captured("p1", "write report", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  blockTicked("b1", lamport: 5), completed("p1", on: "2026-10-19", lamport: 6),
]

/// "water plants" is a series with two blocks on Monday, the first one ticked.
private let seriesWithTickedBlock = [
  captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
  entrySet("n1", task: "s1", "morning", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
  entrySet("n2", task: "s1", "evening", done: false, lamport: 4),
  taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
  taskBlockSet("b2", task: "s1", 1080, 1140, on: "2026-10-19", entry: "n2", lamport: 6),
  blockTicked("b1", lamport: 7),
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
@Suite("When a finished block on Today is clicked")
struct FinishedBlockSelectionTests {
  @Test(
    "the card of a completed task is shown, completed and reopenable",
    .scenario("day-calendar", "Card of a completed task"))
  func aCompletedTaskHasACard() {
    let library = makeLibrary(completedStandalone)
    #expect(library.planDone.map(\.entry.task.id) == [TaskID("p1")])

    library.selection = TaskID("p1")

    #expect(library.selectedTask?.id == TaskID("p1"))
    #expect(library.cardTarget == .task(TaskID("p1")))
    #expect(library.completedTaskIDs.contains(TaskID("p1")))
    #expect(library.reopenableTaskIDs.contains(TaskID("p1")))
  }

  @Test(
    "the card of the task of a ticked block is shown and is not completed",
    .scenario("day-calendar", "Card of a ticked block's task"))
  func aTickedBlocksTaskHasACard() {
    let library = makeLibrary(seriesWithTickedBlock)
    #expect(library.planDone.map(\.blockID) == [BlockID("b1")])

    library.selection = TaskID("s1")

    #expect(library.selectedTask?.id == TaskID("s1"))
    #expect(!library.completedTaskIDs.contains(TaskID("s1")))
  }
}
