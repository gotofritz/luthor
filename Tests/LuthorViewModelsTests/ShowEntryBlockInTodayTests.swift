import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@testable import LuthorViewModels

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(
  _ events: [EventEnvelope], on section: NavigationSection, log: InMemoryEventLog? = nil
) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: log ?? InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 480 })
  library.reload()
  library.show(section)
  return library
}

@MainActor
@Suite("When a block of an entry is shown from another view")
struct ShowEntryBlockInTodayTests {
  private static let noBlock =
    [
      captured("p1", "write report", lamport: 1),
      entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-21", lamport: 2),
    ]
  private static let withBlock =
    [
      captured("p1", "write report", lamport: 1),
      entrySet("e1", task: "p1", "outline", done: false, on: "2026-10-23", lamport: 2),
      taskBlockSet("b1", task: "p1", 600, 660, on: "2026-10-23", entry: "e1", lamport: 3),
    ]

  @Test(
    "making a block from the Projects view shows Today on its day, centred, with the task selected",
    .scenario("entries-and-steps", "From another view"))
  func madeFromProjects() {
    let library = makeLibrary(Self.noBlock, on: .projects)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.section == .today)
    #expect(library.planDate == date("2026-10-21"))
    #expect(library.gridReveal != nil)
    #expect(library.selection == TaskID("p1"))
  }

  @Test(
    "making a block while the day's review is shown goes back to Today",
    .scenario("entries-and-steps", "From Review"))
  func madeFromReview() {
    let library = makeLibrary(Self.noBlock, on: .review)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.section == .today)
    #expect(library.planDate == date("2026-10-21"))
  }

  @Test(
    "when no block is made the view, the day and the selection stay",
    .scenario("entries-and-steps", "Nothing made"))
  func nothingMade() {
    let events =
      Self.noBlock + [estimated("p1", as: 1_500, lamport: 3)]
    let library = makeLibrary(events, on: .projects)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.section == .projects)
    #expect(library.selection == nil)
    #expect(library.gridReveal == nil)
    #expect(library.planDate == monday)
  }

  @Test(
    "clicking the day and times of an entry with a block shows Today on that day with the task selected",
    .scenario("entries-and-steps", "Shown from another view"))
  func shownFromProjects() {
    let log = InMemoryEventLog(Self.withBlock)
    let library = makeLibrary(Self.withBlock, on: .projects, log: log)

    library.showBlock(of: EntryID("e1"), in: TaskID("p1"))

    #expect(library.section == .today)
    #expect(library.planDate == date("2026-10-23"))
    #expect(library.gridReveal?.minute == 630)
    #expect(library.selection == TaskID("p1"))
    #expect(log.events.count == Self.withBlock.count)
  }

  @Test(
    "on Today the section stays and the task is selected",
    .scenario("entries-and-steps", "Shown from another view"))
  func shownOnToday() {
    let library = makeLibrary(Self.withBlock, on: .today)

    library.showBlock(of: EntryID("e1"), in: TaskID("p1"))

    #expect(library.section == .today)
    #expect(library.selection == TaskID("p1"))
  }

  @Test(
    "the Today and Tomorrow buttons of the calendar icon make the block on those days",
    .scenario("entries-and-steps", "Today from the icon"), .scenario("entries-and-steps", "Tomorrow from the icon"),
    arguments: [0, 1])
  func todayAndTomorrow(daysAhead: Int) {
    let library = makeLibrary(
      [captured("p1", "write report", lamport: 1), entrySet("e1", task: "p1", "outline", done: false, lamport: 2)],
      on: .projects)
    let day = library.today.adding(days: daysAhead)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: day)

    #expect(library.entries(of: TaskID("p1")).first?.date == day)
    #expect(library.state.blocks(of: TaskID("p1")).first?.date == day)
  }

  @Test(
    "a second entry, added after going back to Projects, gets its block on today or tomorrow too",
    .scenario("entries-and-steps", "Today from the icon"), .scenario("entries-and-steps", "Tomorrow from the icon"),
    arguments: [0, 1])
  func secondEntryAfterGoingBack(daysAhead: Int) throws {
    let library = makeLibrary(
      [captured("p1", "write report", lamport: 1), entrySet("e1", task: "p1", "outline", done: false, lamport: 2)],
      on: .projects)
    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: library.today)
    library.showInProjects(TaskID("p1"))
    library.addEntry(to: TaskID("p1"), text: "draft")
    let second = try #require(library.entries(of: TaskID("p1")).first { $0.text == "draft" })
    let day = library.today.adding(days: daysAhead)

    library.scheduleFromEntry(second.id, of: TaskID("p1"), on: day)

    #expect(library.entries(of: TaskID("p1")).first { $0.id == second.id }?.date == day)
    #expect(library.state.blocks(of: TaskID("p1")).contains { $0.block.entryID == second.id && $0.date == day })
  }

  @Test(
    "a day with no room says so",
    .scenario("entries-and-steps", "No room"))
  func noRoomIsSaid() {
    let library = makeLibrary(Self.noBlock + [estimated("p1", as: 1_500, lamport: 3)], on: .projects)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.errorMessage?.contains("no room") == true)
  }

  @Test(
    "a someday task is promoted, planned for the day and given the block",
    .scenario("entries-and-steps", "A someday task"))
  func somedayIsPromoted() {
    let library = makeLibrary(Self.noBlock + [prioritized("p1", as: .someday, lamport: 3)], on: .projects)

    library.scheduleFromEntry(EntryID("e1"), of: TaskID("p1"), on: date("2026-10-21"))

    #expect(library.errorMessage == nil)
    #expect(library.state.context(.default).openTasks.first { $0.id == TaskID("p1") }?.priority == nil)
    #expect(library.state.blocks(of: TaskID("p1")).contains { $0.block.entryID == EntryID("e1") })
  }

  @Test(
    "the cross of an entry removes its block, and one Undo brings both back",
    .scenario("entries-and-steps", "Removed with its blocks"), .scenario("entries-and-steps", "Removal undone"))
  func crossRemovesTheBlock() {
    let library = makeLibrary(Self.withBlock, on: .projects)

    library.removeEntry(EntryID("e1"), of: TaskID("p1"))

    #expect(library.state.blocks(of: TaskID("p1")).isEmpty)
    #expect(library.entries(of: TaskID("p1")).isEmpty)

    library.undo()

    #expect(library.entries(of: TaskID("p1")).map(\.id) == [EntryID("e1")])
    #expect(library.state.blocks(of: TaskID("p1")).map(\.block.id) == [BlockID("b1")])
  }
}
