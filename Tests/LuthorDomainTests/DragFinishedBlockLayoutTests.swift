import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

/// "write report" is completed with its block at 09:00-10:00; the ticked block of the series "water plants" stands at
/// 10:00-11:00; "call Ana" is open with a block at 14:00-15:00.
private let day = [
  captured("p1", "write report", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  blockTicked("b1", lamport: 5), completed("p1", on: "2026-10-19", lamport: 6),
  captured("s1", "water plants", lamport: 7), modeSet("s1", .multiple, lamport: 8),
  entrySet("n1", task: "s1", "morning", done: true, on: "2026-10-19", at: 600, minutes: 60, lamport: 9),
  taskBlockSet("b2", task: "s1", 600, 660, on: "2026-10-19", entry: "n1", lamport: 10),
  blockTicked("b2", lamport: 11),
  captured("t1", "call Ana", lamport: 12), estimated("t1", as: 60, lamport: 13),
  scheduled("t1", on: "2026-10-19", lamport: 14),
  taskBlockSet("b3", task: "t1", 840, 900, on: "2026-10-19", lamport: 15),
]

private func plan() -> DayPlan {
  LibraryState.replay(day).plan(for: .default, on: monday, today: monday)
}

private func finished(_ id: String, task: String, _ start: Int, _ end: Int) -> DayBlock {
  DayBlock(id: BlockID(id), title: "", start: start, end: end, taskID: TaskID(task), isDone: true)
}

@Suite("When a finished block is dragged on the day")
struct DragFinishedBlockLayoutTests {
  @Test(
    "the block of a completed task lands at the drop time, and nothing else moves",
    .scenario("day-calendar", "Dragged to a new time"))
  func aCompletedTasksBlockLandsWhereDropped() {
    let layout = plan().layout(movingBlock: finished("b1", task: "p1", 900, 960))

    #expect(layout.done.map(\.blockID) == [BlockID("b2"), BlockID("b1")])
    #expect(layout.done.map(\.start) == [600, 900])
    #expect(layout.done.map(\.end) == [660, 960])
    #expect(layout.slots.map(\.blockID) == [BlockID("b3")])
    #expect(layout.slots.map(\.start) == [840])
  }

  @Test(
    "the ticked block of an open task lands at the drop time too",
    .scenario("day-calendar", "Dragged ticked block of a repeating task"))
  func aTickedBlockLandsWhereDropped() {
    let layout = plan().layout(movingBlock: finished("b2", task: "s1", 700, 760))

    #expect(layout.done.map(\.blockID) == [BlockID("b1"), BlockID("b2")])
    #expect(layout.done.map(\.start) == [540, 700])
  }

  @Test(
    "dropped on another finished block it lands after it, and neither overlaps the other",
    .scenario("day-calendar", "Dropped on another finished block"))
  func aFinishedBlockDoesNotLandOnAnother() {
    let layout = plan().layout(movingBlock: finished("b1", task: "p1", 620, 680))

    #expect(layout.done.map(\.blockID) == [BlockID("b2"), BlockID("b1")])
    #expect(layout.done.map(\.start) == [600, 660])
    #expect(layout.done.map(\.end) == [660, 720])
  }

  @Test(
    "an open block dropped on a finished one goes round it",
    .scenario("day-calendar", "Something dropped on a finished block"))
  func anOpenBlockGoesRound() {
    let open = DayBlock(id: BlockID("b3"), title: "", start: 560, end: 620, taskID: TaskID("t1"))

    let layout = plan().layout(movingBlock: open)

    #expect(layout.done.map(\.start) == [540, 600])
    #expect(layout.slots.map(\.start) == [660])
  }
}
