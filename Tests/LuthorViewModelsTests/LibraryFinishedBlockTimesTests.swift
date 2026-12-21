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
@Suite("When Edit Times is used on a finished block")
struct FinishedBlockTimesTests {
  @Test("the times form of a finished block starts at the block's times")
  func theFormStartsAtTheBlocksTimes() throws {
    let library = makeLibrary(completedStandalone)

    let form = try #require(library.timesForm(ofBlock: BlockID("b1")))

    #expect(form.time(.aStart) == 540)
    #expect(form.time(.aEnd) == 600)
  }

  @Test(
    "the block of a completed task takes the new times and the task stays completed",
    .scenario("day-calendar", "A completed task with no repeat rule"))
  func aCompletedTasksBlockMoves() throws {
    let library = makeLibrary(completedStandalone)
    var form = try #require(library.timesForm(ofBlock: BlockID("b1")))
    form.set(.aStart, to: 600)

    library.applyTimes(form, toBlock: BlockID("b1"))

    #expect(library.planDone.map(\.start) == [600])
    #expect(library.planDone.map(\.end) == [660])
    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
    #expect(library.state.context(.default).completedTasks.first?.item.estimate == 60)
  }

  @Test(
    "the ticked entry follows the block, and one undo takes both back",
    .scenario("day-calendar", "A ticked block of a repeating task"))
  func theEntryFollowsAndOneUndoTakesBothBack() throws {
    let library = makeLibrary(seriesTicked)
    var form = try #require(library.timesForm(ofBlock: BlockID("b1")))
    form.set(.aStart, to: 600)

    library.applyTimes(form, toBlock: BlockID("b1"))

    #expect(library.entries(of: TaskID("s1")).first?.start == 600)
    #expect(library.entries(of: TaskID("s1")).first?.minutes == 60)

    library.undo()

    #expect(library.state.block(BlockID("b1"))?.block.start == 540)
    #expect(library.entries(of: TaskID("s1")).first?.start == 540)
    #expect(library.entries(of: TaskID("s1")).first?.isDone == true)
  }
}
