import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

private let plain = [captured("p1", "write report", lamport: 1)]

private let withEntries = [
  captured("s1", "plan the trip", lamport: 1),
  entrySet("n1", task: "s1", "book flights", done: true, on: "2026-10-19", at: 540, minutes: 60, lamport: 2),
  entrySet("n2", task: "s1", "book hotel", done: false, lamport: 3),
]

private let withBlock = [
  captured("b1t", "paint", lamport: 1), estimated("b1t", as: 60, lamport: 2),
  scheduled("b1t", on: "2026-10-19", lamport: 3),
  taskBlockSet("b1", task: "b1t", 540, 600, on: "2026-10-19", lamport: 4),
]

private let weekly = RepeatRule(every: 1, unit: .week)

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
@Suite("When a task is ticked")
struct TickTaskViewModelTests {
  @Test("it is completed on that day", .scenario("task-completion", "A task is ticked"))
  func tickCompletesIt() {
    let library = makeLibrary(plain)

    library.complete(TaskID("p1"))

    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
    #expect(library.state.context(.default).openTasks.isEmpty)
  }

  @Test(
    "the entry not ticked is dropped and the ticked one stays",
    .scenario("task-completion", "A task with entries is ticked"))
  func tickDropsOpenEntries() {
    let library = makeLibrary(withEntries)

    library.complete(TaskID("s1"))

    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("s1")])
    #expect(library.entries(of: TaskID("s1")).map(\.id) == [EntryID("n1")])
  }

  @Test(
    "a task with a repeat rule finishes its occurrence and stays open",
    .scenario("task-completion", "A repeating task is ticked"))
  func tickFinishesAnOccurrence() {
    let library = makeLibrary(plain + [repeatSet("p1", weekly, lamport: 2)])

    library.complete(TaskID("p1"))

    #expect(library.state.context(.default).openTasks.map(\.id) == [TaskID("p1")])
    #expect(library.entries(of: TaskID("p1")).contains { $0.isDone == true })
  }

  @Test(
    "the tick says Done this time for a repeating task and Complete for any other",
    .scenario("task-completion", "The tooltip"))
  func tooltipFollowsTheRule() {
    #expect(makeLibrary(plain + [repeatSet("p1", weekly, lamport: 2)]).isRepeating(TaskID("p1")))
    #expect(!makeLibrary(plain).isRepeating(TaskID("p1")))
  }

  @Test(
    "the block of a task with no rule ticks with its entry and the task stays open",
    .scenario("task-completion", "A task with one block"))
  func tickingTheBlockLogsTheSitting() {
    let library = makeLibrary(withBlock)

    library.tickBlock(BlockID("b1"))

    #expect(library.state.block(BlockID("b1"))?.block.isDone == true)
    #expect(library.entries(of: TaskID("b1t")).map(\.isDone) == [true])
    #expect(library.state.context(.default).openTasks.map(\.id) == [TaskID("b1t")])
  }

  @Test(
    "Finished in the menu of a block ticks it and completes the task",
    .scenario("task-completion", "Finished from the menu"))
  func finishedFromTheMenu() {
    let library = makeLibrary(withBlock)

    library.tickBlock(BlockID("b1"), as: .finished)

    #expect(library.state.block(BlockID("b1"))?.block.isDone == true)
    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("b1t")])
  }

  @Test(
    "Task finished on a task with a repeat rule completes it and makes no next one",
    .scenario("entries-and-steps", "A repeating task is finished"))
  func finishingARepeatingTask() {
    let library = makeLibrary(plain + [repeatSet("p1", weekly, lamport: 2)])

    library.finishTask(TaskID("p1"))

    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
    #expect(library.state.context(.default).openTasks.isEmpty)
  }
}

@MainActor
@Suite("When Log Done is chosen")
struct LogDoneViewModelTests {
  @Test(
    "a ticked Done entry with the day and the time now is added and the task stays open",
    .scenario("entries-and-steps", "Logged now"))
  func loggedNow() throws {
    let library = makeLibrary(plain)

    library.logDone(TaskID("p1"))

    let entry = try #require(library.entries(of: TaskID("p1")).last)
    #expect(entry.text == "Done")
    #expect(entry.isDone == true)
    #expect(entry.date == monday)
    #expect(entry.start == 480)
    #expect((entry.minutes ?? 0) == 0)
    #expect(library.state.context(.default).openTasks.map(\.id) == [TaskID("p1")])
  }

  @Test(
    "the entry takes the open block's start and length and the block is ticked",
    .scenario("entries-and-steps", "Logged with a block"))
  func loggedWithABlock() throws {
    let library = makeLibrary(withBlock)

    library.logDone(TaskID("b1t"))

    let entry = try #require(library.entries(of: TaskID("b1t")).last)
    #expect(entry.isDone == true)
    #expect(entry.start == 540)
    #expect(entry.minutes == 60)
    #expect(library.state.block(BlockID("b1"))?.block.isDone == true)
  }

  @Test("a task planned for today is planned for no day", .scenario("entries-and-steps", "Off the day"))
  func offTheDay() {
    let library = makeLibrary(plain + [scheduled("p1", on: "2026-10-19", lamport: 2)])

    library.logDone(TaskID("p1"))

    #expect(library.scheduledDate(of: TaskID("p1")) == nil)
  }

  @Test(
    "a task with a repeat rule is not offered it", .scenario("entries-and-steps", "Not for a repeating task"))
  func notForARepeatingTask() {
    #expect(makeLibrary(plain).canLogDone(TaskID("p1")))
    #expect(!makeLibrary(plain + [repeatSet("p1", weekly, lamport: 2)]).canLogDone(TaskID("p1")))
  }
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
    "the task is planned for that date, its open blocks come along and the entry gets a block",
    .scenario("entries-and-steps", "Clicking a date"), .scenario("day-planning", "The entry plans the task"))
  func plansTheTask() throws {
    let library = makeLibrary(Self.planned + [estimated("p1", as: 45, lamport: 5)])

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.scheduledDate(of: TaskID("p1")) == date("2026-10-21"))
    #expect(library.state.block(BlockID("b1"))?.date == date("2026-10-21"))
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
    "nothing is written when the day has no room for the block", .scenario("entries-and-steps", "No room"))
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

@Suite("When the estimate of a card is placed")
struct CardEstimateTests {
  @Test(
    "a task's is below its entries", .scenario("cards", "Below the entries"), .scenario("cards", "Below the heading"))
  func taskEstimateIsUnderTheEntries() {
    #expect(CardEstimate.placement(forProject: false) == .underEntries)
  }

  @Test("a task's says it is the length of each block", .scenario("cards", "What it says"))
  func taskLabel() {
    #expect(CardEstimate.label(forProject: false) == "Each block")
  }

  @Test("a project's stays among its fields and says nothing of blocks", .scenario("cards", "A project"))
  func projectEstimate() {
    #expect(CardEstimate.placement(forProject: true) == .inFields)
    #expect(CardEstimate.label(forProject: true) == "Estimate")
  }
}

@MainActor
@Suite("When the card of a task has its Task Done button")
struct CardDoneViewModelTests {
  @Test("it completes a task with no repeat rule", .scenario("cards", "Done from the card"))
  func completesTheTask() {
    let library = makeLibrary(plain)

    library.completeFromCard(TaskID("p1"))

    #expect(library.state.context(.default).completedTasks.map(\.item.id) == [TaskID("p1")])
  }

  @Test(
    "a task with a repeat rule is offered Done This Time, which finishes the occurrence and leaves it open",
    .scenario("cards", "A repeating task"))
  func finishesTheOccurrence() {
    let library = makeLibrary(plain + [repeatSet("p1", weekly, lamport: 2)])

    #expect(CardDone.title(isRepeating: library.isRepeating(TaskID("p1"))) == "Done This Time")
    library.completeFromCard(TaskID("p1"))

    #expect(library.state.context(.default).openTasks.map(\.id) == [TaskID("p1")])
    #expect(library.entries(of: TaskID("p1")).contains { $0.isDone == true })
    #expect(CardDone.title(isRepeating: false) == "Task Done")
  }

  @Test("a completed task is not offered it", .scenario("cards", "A completed task"))
  func notForACompletedTask() {
    let library = makeLibrary(plain + [completed("p1", on: "2026-10-19", lamport: 2)])

    #expect(!library.canCompleteFromCard(TaskID("p1")))
    #expect(makeLibrary(plain).canCompleteFromCard(TaskID("p1")))
  }
}
