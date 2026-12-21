import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

private let completedStandalone = [
  captured("p1", "write report", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
  blockTicked("b1", lamport: 5), completed("p1", on: "2026-10-19", lamport: 6),
]

private let seriesTicked = [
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
@Suite("When a finished block is dragged on Today")
struct DragFinishedBlockTests {
  @Test(
    "the block of a completed task follows the pointer and keeps its length, and the task stays completed",
    .scenario("day-calendar", "Dragged to a new time"))
  func aCompletedTasksBlockIsDragged() {
    let library = makeLibrary(completedStandalone)

    library.previewBlock(BlockID("b1"), toStart: 900)
    #expect(library.planDone.map(\.start) == [900])

    library.moveBlock(BlockID("b1"), toStart: 900)
    library.blockPreview = nil

    #expect(library.planDone.map(\.start) == [900])
    #expect(library.planDone.map(\.end) == [960])
    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
  }

  @Test(
    "the ticked entry follows the drop, and one undo takes both back",
    .scenario("day-calendar", "Dragged ticked block of a repeating task"))
  func theEntryFollowsTheDrop() {
    let library = makeLibrary(seriesTicked)

    library.moveBlock(BlockID("b1"), toStart: 600)

    #expect(library.state.block(BlockID("b1"))?.block.start == 600)
    #expect(library.entries(of: TaskID("s1")).first?.start == 600)
    #expect(library.entries(of: TaskID("s1")).first?.minutes == 60)
    #expect(library.entries(of: TaskID("s1")).first?.isDone == true)

    library.undo()

    #expect(library.state.block(BlockID("b1"))?.block.start == 540)
    #expect(library.entries(of: TaskID("s1")).first?.start == 540)
  }

  @Test("the tip over a dragged finished block says where it would land")
  func theTipSaysWhereItWouldLand() {
    let library = makeLibrary(completedStandalone)

    library.previewBlock(BlockID("b1"), toStart: 900)

    #expect(library.dragTip(ofBlock: BlockID("b1")) == "15:00 - 16:00 write report")
  }

  @Test("an untracked block that is ticked stays where it is")
  func aTickedUntrackedBlockStays() {
    let library = makeLibrary([
      untrackedBlockSet("u1", "Lunch", 720, 780, on: "2026-10-19", lamport: 1), blockTicked("u1", lamport: 2),
    ])

    library.moveBlock(BlockID("u1"), toStart: 900)

    #expect(library.state.block(BlockID("u1"))?.block.start == 720)
  }
}
