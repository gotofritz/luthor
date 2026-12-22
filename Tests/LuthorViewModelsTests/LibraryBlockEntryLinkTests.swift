import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

private let series = [
  captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
  entrySet("n1", task: "s1", "morning", done: false, lamport: 3),
  entrySet("n2", task: "s1", "evening", done: false, lamport: 4),
  taskBlockSet("b1", task: "s1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 5),
  taskBlockSet("b2", task: "s1", 1080, 1140, on: "2026-10-20", entry: "n2", lamport: 6),
]

private let standalone = [
  captured("p1", "write", lamport: 1), estimated("p1", as: 60, lamport: 2),
  scheduled("p1", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
]

@MainActor
private func makeLibrary(_ events: [EventEnvelope]) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 480 })
  library.reload()
  return library
}

@MainActor
@Suite("When the tick of a block is clicked")
struct ToggleBlockViewModelTests {
  @Test("it ticks the block and its entry, and clicking again unticks both, with no entry added")
  func clickingTwiceToggles() {
    let library = makeLibrary(series)

    library.toggleBlock(BlockID("b2"))
    #expect(library.state.block(BlockID("b2"))?.block.isDone == true)
    #expect(library.entries(of: TaskID("s1")).map(\.isDone) == [false, true])

    library.toggleBlock(BlockID("b2"))
    #expect(library.state.block(BlockID("b2"))?.block.isDone == false)
    #expect(library.entries(of: TaskID("s1")).map(\.isDone) == [false, false])
  }

  @Test("only a task with a repeat rule ends with Task finished")
  func repeatingTasksEndWithTaskFinished() {
    #expect(
      makeLibrary(series + [repeatSet("s1", RepeatRule(every: 1, unit: .week), lamport: 9)]).isRepeating(TaskID("s1")))
    #expect(!makeLibrary(standalone).isRepeating(TaskID("p1")))
  }
}

@MainActor
@Suite("When a series is finished")
struct FinishTaskViewModelTests {
  @Test("Task finished completes it, drops its entries not ticked and adds none")
  func finishCompletesIt() {
    let library = makeLibrary(series)

    library.finishTask(TaskID("s1"))

    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("s1")])
    #expect(library.entries(of: TaskID("s1")).isEmpty)
  }
}

@MainActor
@Suite("When an entry has a block")
struct EntryWithBlockViewModelTests {
  @Test("it shows the block's day, start and length even while it is not ticked")
  func detailComesFromTheBlock() throws {
    let library = makeLibrary(series)
    let entry = try #require(library.entries(of: TaskID("s1")).last)

    #expect(library.detail(of: entry, in: TaskID("s1")) == "2026-10-20 18:00 1h")
  }

  @Test("a plain entry shows what it has")
  func plainEntryDetail() {
    let library = makeLibrary(series + [entrySet("n3", task: "s1", "fern", done: true, on: "2026-10-18", lamport: 7)])

    let plain = library.entries(of: TaskID("s1")).last
    #expect(plain.flatMap { library.detail(of: $0, in: TaskID("s1")) } == "2026-10-18")
  }

  @Test("a block is labelled with its task and its entry", .scenario("blocks", "A block is named after its entry"))
  func blockLabelHasTaskAndEntry() throws {
    let library = makeLibrary(series)
    let task = try #require(library.state.context(.default).openTasks.first { $0.id == TaskID("s1") })

    #expect(library.blockLabel(of: task, block: BlockID("b1")) == "water plants - morning")
    #expect(library.blockLabel(of: task, block: BlockID("b2")) == "water plants - evening")
  }

  @Test(
    "a block with no entry, or a dash for one, or no block at all, is labelled with the task alone",
    .scenario("blocks", "A block with no entry text"))
  func blockLabelFallsBackToTitle() throws {
    let library = makeLibrary(
      standalone + [
        entrySet("d1", task: "p1", "-", done: false, lamport: 5),
        taskBlockSet("b9", task: "p1", 600, 660, on: "2026-10-19", entry: "d1", lamport: 6),
      ])
    let task = try #require(library.state.context(.default).openTasks.first { $0.id == TaskID("p1") })

    #expect(library.blockLabel(of: task, block: BlockID("b1")) == "write")
    #expect(library.blockLabel(of: task, block: BlockID("b9")) == "write")
    #expect(library.blockLabel(of: task, block: nil as BlockID?) == "write")
  }

  @Test("pointing at a block highlights its entry and no other, and pointing at an entry highlights its block")
  func hoverHighlights() {
    let library = makeLibrary(series)

    library.hover(block: BlockID("b1"))
    #expect(library.isHighlighted(entry: EntryID("n1")))
    #expect(!library.isHighlighted(entry: EntryID("n2")))
    #expect(library.isHighlighted(block: BlockID("b1")))

    library.hover(block: nil)
    library.hover(entry: EntryID("n2"))
    #expect(library.isHighlighted(block: BlockID("b2")))
    #expect(!library.isHighlighted(block: BlockID("b1")))
    #expect(!library.isHighlighted(entry: EntryID("n1")))
  }
}

@MainActor
@Suite("When the card of a task is changed")
struct CardBlockViewModelTests {
  @Test("a new Planned for day takes the open block along and leaves none on the old day")
  func plannedDayMovesTheBlock() {
    let library = makeLibrary(standalone)

    library.schedule(TaskID("p1"), on: date("2026-10-22"), keepingStart: true)

    #expect(library.state.blocks(of: TaskID("p1"), on: monday).isEmpty)
    #expect(library.state.blocks(of: TaskID("p1"), on: date("2026-10-22")).map(\.start) == [540])
    #expect(library.state.blocks(of: TaskID("p1")).count == 1)
  }

  @Test("a new estimate resizes the block of a standalone task")
  func estimateResizesTheBlock() {
    let library = makeLibrary(standalone)

    library.estimate(TaskID("p1"), as: 90)

    #expect(library.state.block(BlockID("b1"))?.block.end == 630)
  }

  @Test("a new estimate leaves a past block of a series alone")
  func estimateLeavesThePast() {
    let library = LibraryViewModel(
      log: InMemoryEventLog(series), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-10-20") }, now: { 480 })
    library.reload()

    library.estimate(TaskID("s1"), as: 45)

    #expect(library.state.block(BlockID("b1"))?.block.end == 600)
    #expect(library.state.block(BlockID("b2"))?.block.end == 1125)
  }

  @Test("Add Another Block is offered on any open task")
  func addAnotherBlockIsOfferedOnAnyOpenTask() {
    #expect(makeLibrary(series).canAddAnotherBlock(of: TaskID("s1")))
    #expect(makeLibrary(standalone).canAddAnotherBlock(of: TaskID("p1")))
  }
}
