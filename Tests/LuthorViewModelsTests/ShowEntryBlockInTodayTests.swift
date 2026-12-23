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
}
