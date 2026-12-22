import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

private let plain = [captured("p1", "write report", lamport: 1)]

@MainActor
private func makeLibrary(_ events: [EventEnvelope], log: InMemoryEventLog? = nil) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: log ?? InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 480 })
  library.reload()
  library.show(.today)
  return library
}

@MainActor
@Suite("When the date of an entry is clicked")
struct ScheduleFromEntryViewModelTests {
  private static let planned =
    plain + [
      scheduled("p1", on: "2026-10-19", lamport: 2),
      entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", lamport: 3),
      taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", lamport: 4),
    ]
  /// Two entries dated today are ticked (the first with its block) and two are not: the work still to do.
  private static let doneToday =
    plain + [
      scheduled("p1", on: "2026-10-19", lamport: 2),
      entrySet("e1", task: "p1", "research", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 3),
      taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", entry: "e1", lamport: 4),
      entrySet("e2", task: "p1", "cook", done: false, on: "2026-10-19", lamport: 5),
      entrySet("e3", task: "p1", "lunch", done: false, on: "2026-10-19", lamport: 6),
      blockTicked("b1", lamport: 7),
    ]

  @Test(
    "the task is on that date, the entry gets a block, and the blocks of its other entries stay where they are",
    .scenario("entries-and-steps", "Clicking a date"), .scenario("day-planning", "The entry plans the task"))
  func plansTheTask() throws {
    let library = makeLibrary(Self.planned + [estimated("p1", as: 45, lamport: 5)])

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.state.plannedDays(of: TaskID("p1")) == [monday, date("2026-10-21")])
    #expect(library.state.block(BlockID("b1"))?.date == monday)
    let made = try #require(library.state.blocks(of: TaskID("p1")).first { $0.block.id != BlockID("b1") })
    #expect(made.block.entryID == EntryID("e1"))
    #expect(made.date == date("2026-10-21"))
    #expect((made.block.start, made.block.end) == (600, 645))
  }

  @Test(
    "a block for the entry is put on the day when the task is planned for it already",
    .scenario("entries-and-steps", "Already planned that day"))
  func blockWhenAlreadyPlanned() throws {
    let library = makeLibrary(Self.doneToday + [estimated("p1", as: 30, lamport: 8)])

    library.scheduleFromEntry(EntryID("e2"), of: TaskID("p1"), on: monday)

    let made = try #require(library.state.blocks(of: TaskID("p1")).first { $0.block.entryID == EntryID("e2") })
    #expect(made.date == monday)
    #expect((made.block.start, made.block.end) == (600, 630))
    #expect(library.state.block(BlockID("b1"))?.block.isDone == true)
  }

  @Test(
    "the block is for the entry whose date was clicked, not the first free one",
    .scenario("entries-and-steps", "A chosen entry"))
  func blockForTheChosenEntry() {
    let library = makeLibrary(Self.doneToday)

    library.scheduleFromEntry(EntryID("e3"), of: TaskID("p1"), on: monday)

    let blocks = library.state.blocks(of: TaskID("p1"))
    #expect(blocks.contains { $0.block.entryID == EntryID("e3") })
    #expect(!blocks.contains { $0.block.entryID == EntryID("e2") })
  }

  @Test(
    "a day chosen for an entry that has a date moves it, plans the task and makes a block there",
    .scenario("entries-and-steps", "Changing a date"))
  func changingADate() throws {
    let library = makeLibrary(
      plain + [entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", lamport: 2)])

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-23"))

    #expect(library.entries(of: TaskID("p1")).first?.date == date("2026-10-23"))
    #expect(library.scheduledDate(of: TaskID("p1")) == date("2026-10-23"))
    let made = try #require(library.state.blocks(of: TaskID("p1")).first)
    #expect(made.date == date("2026-10-23"))
    #expect(made.block.entryID == EntryID("e1"))
  }

  @Test(
    "a day chosen for an entry with no date gives it the date and a block and plans the task, in one step to undo",
    .scenario("entries-and-steps", "An entry with no date"))
  func dateChosenFromTheCalendarIcon() {
    let library = makeLibrary(plain + [entrySet("e1", task: "p1", "outline", done: false, lamport: 2)])

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-22"))

    #expect(library.entries(of: TaskID("p1")).first { $0.id == EntryID("e1") }?.date == date("2026-10-22"))
    #expect(library.scheduledDate(of: TaskID("p1")) == date("2026-10-22"))
    #expect(library.state.blocks(of: TaskID("p1")).first?.block.entryID == EntryID("e1"))

    library.undo()

    #expect(library.entries(of: TaskID("p1")).first { $0.id == EntryID("e1") }?.date == nil)
    #expect(library.scheduledDate(of: TaskID("p1")) == nil)
    #expect(library.state.blocks(of: TaskID("p1")).isEmpty)
  }

  @Test(
    "nothing is written when the day has no room for the block, and the day and the grid stay as they were",
    .scenario("entries-and-steps", "No room"), .scenario("entries-and-steps", "Nothing made"))
  func noRoom() {
    let events =
      plain + [
        estimated("p1", as: 1_500, lamport: 2),
        entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", lamport: 3),
      ]
    let log = InMemoryEventLog(events)
    let library = makeLibrary(events, log: log)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(log.events.count == events.count)
    #expect(library.gridReveal == nil)
    #expect(library.planDate == monday)
  }

  @Test(
    "the grid is asked to centre the block that was made",
    .scenario("entries-and-steps", "The block is centred"))
  func gridCentresTheBlock() throws {
    let library = makeLibrary(Self.doneToday + [estimated("p1", as: 30, lamport: 8)])
    #expect(library.gridReveal == nil)

    library.scheduleFromEntry(EntryID("e2"), of: TaskID("p1"), on: monday)

    let made = try #require(library.state.blocks(of: TaskID("p1")).first { $0.block.entryID == EntryID("e2") })
    #expect(library.gridReveal?.minute == (made.block.start + made.block.end) / 2)
    #expect(library.planDate == monday)
  }

  @Test(
    "the plan shows the day of the block when it was on another day",
    .scenario("entries-and-steps", "Another day"))
  func dayChangesToTheBlocksDay() {
    let library = makeLibrary(
      plain + [entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-23", lamport: 2)])
    #expect(library.planDate == monday)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-23"))

    #expect(library.planDate == date("2026-10-23"))
    #expect(library.gridReveal != nil)
  }

  @Test(
    "a second click on the same day asks again, and the request can be taken",
    .scenario("entries-and-steps", "The block is centred"))
  func eachClickAsksAgain() {
    let library = makeLibrary(Self.doneToday + [estimated("p1", as: 30, lamport: 8)])
    library.scheduleFromEntry(EntryID("e2"), of: TaskID("p1"), on: monday)
    let first = library.gridReveal

    library.scheduleFromEntry(EntryID("e3"), of: TaskID("p1"), on: monday)

    #expect(library.gridReveal != nil && library.gridReveal != first)
  }

  @Test(
    "going to another day by hand drops a request the grid has not used",
    .scenario("entries-and-steps", "The block is centred"))
  func navigatingDropsTheRequest() {
    let library = makeLibrary(Self.doneToday + [estimated("p1", as: 30, lamport: 8)])
    library.scheduleFromEntry(EntryID("e2"), of: TaskID("p1"), on: monday)
    #expect(library.gridReveal != nil)

    library.showNextDay()

    #expect(library.gridReveal == nil)
  }

  @Test(
    "a ticked entry, or one with a block, shows its date as text; any other has a date to click",
    .scenario("entries-and-steps", "History is text"), .scenario("entries-and-steps", "The date is its own target"))
  func onlyAnOpenEntryWithNoBlockHasAClickableDate() throws {
    let library = makeLibrary(
      plain + [
        entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", lamport: 2),
        entrySet("e2", task: "p1", "draft", done: true, on: "2026-10-18", lamport: 3),
        entrySet("e3", task: "p1", "review", done: false, on: "2026-10-22", lamport: 4),
        taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-22", entry: "e3", lamport: 5),
      ])
    let entries = library.entries(of: TaskID("p1"))
    let byID = { (id: String) in entries.first { $0.id == EntryID(id) }! }  // swiftlint:disable:this force_unwrapping

    #expect(library.canScheduleFromEntry(byID("e1"), in: TaskID("p1")))
    #expect(!library.canScheduleFromEntry(byID("e2"), in: TaskID("p1")))
    #expect(!library.canScheduleFromEntry(byID("e3"), in: TaskID("p1")))
  }

  @Test(
    "editing the text of an entry keeps its day, start and length",
    .scenario("entries-and-steps", "The date stays while editing"))
  func editingKeepsTheDetails() throws {
    let library = makeLibrary(
      plain + [entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", at: 600, minutes: 30, lamport: 2)])

    library.updateEntry(EntryID("e1"), of: TaskID("p1"), text: "outline v2")

    let entry = try #require(library.entries(of: TaskID("p1")).first)
    #expect(entry.text == "outline v2")
    #expect(entry.date == date("2026-10-21"))
    #expect(entry.start == 600)
    #expect(entry.minutes == 30)
  }
}

@MainActor
@Suite("When the day and times of an entry that has a block are clicked")
struct ShowBlockOfEntryViewModelTests {
  private static let open =
    plain + [
      entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-23", lamport: 2),
      taskBlockSet("b1", task: "p1", 600, 660, on: "2026-10-23", entry: "e1", lamport: 3),
      entrySet("e2", task: "p1", "draft", done: false, lamport: 4),
    ]
  private static let done =
    plain + [
      entrySet("e1", task: "p1", "research", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 2),
      taskBlockSet("b1", task: "p1", 540, 600, on: "2026-10-19", entry: "e1", lamport: 3),
      blockTicked("b1", lamport: 4),
    ]

  @Test(
    "the plan shows the day of an open block and the grid is asked to centre it",
    .scenario("entries-and-steps", "An open block"))
  func opensTheDayOfAnOpenBlock() {
    let library = makeLibrary(Self.open)
    #expect(library.planDate == monday)

    library.showBlock(of: EntryID("e1"), in: TaskID("p1"))

    #expect(library.planDate == date("2026-10-23"))
    #expect(library.gridReveal?.minute == 630)
  }

  @Test(
    "a ticked entry with a ticked block shows it too", .scenario("entries-and-steps", "A done block"))
  func showsADoneBlock() {
    let library = makeLibrary(Self.done)

    library.showBlock(of: EntryID("e1"), in: TaskID("p1"))

    #expect(library.planDate == monday)
    #expect(library.gridReveal?.minute == 570)
  }

  @Test(
    "nothing is written, and only an entry with a block can show one",
    .scenario("entries-and-steps", "Nothing is written"), .scenario("entries-and-steps", "History is text"))
  func writesNothing() throws {
    let log = InMemoryEventLog(Self.open)
    let library = makeLibrary(Self.open, log: log)
    let withBlock = try #require(library.entries(of: TaskID("p1")).first { $0.id == EntryID("e1") })
    let without = try #require(library.entries(of: TaskID("p1")).first { $0.id == EntryID("e2") })
    #expect(library.canShowBlock(of: withBlock, in: TaskID("p1")))
    #expect(!library.canShowBlock(of: without, in: TaskID("p1")))

    library.showBlock(of: EntryID("e1"), in: TaskID("p1"))
    library.showBlock(of: EntryID("e2"), in: TaskID("p1"))

    #expect(log.events.count == Self.open.count)
    #expect(library.gridReveal != nil)
    #expect(library.planDate == date("2026-10-23"))
  }
}
