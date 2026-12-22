import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

/// "lunch with David" takes 30 minutes a sitting. Two entries are done today, each with its ticked block; a third is
/// still to do today and has no block.
private let threeToday = [
  captured("t1", "lunch with David", lamport: 1), estimated("t1", as: 30, lamport: 2),
  entrySet("n1", task: "t1", "invite", done: true, on: "2026-10-19", at: 540, minutes: 30, lamport: 3),
  taskBlockSet("b1", task: "t1", 540, 570, on: "2026-10-19", entry: "n1", lamport: 4), blockTicked("b1", lamport: 5),
  entrySet("n2", task: "t1", "research", done: true, on: "2026-10-19", at: 600, minutes: 30, lamport: 6),
  taskBlockSet("b2", task: "t1", 600, 630, on: "2026-10-19", entry: "n2", lamport: 7), blockTicked("b2", lamport: 8),
  entrySet("n3", task: "t1", "shop", on: "2026-10-19", lamport: 9),
]

private func plan(_ events: [EventEnvelope]) -> DayPlan {
  LibraryState.replay(events).plan(for: .default, on: monday, today: monday)
}

@Suite("When an entry dated a day has no block")
struct EntryStretchTests {
  @Test(
    "it is drawn as a stretch next to the task's ticked blocks, and the task is no candidate",
    .scenario("day-planning", "Next to done blocks"))
  func aStretchNextToDoneBlocks() {
    let day = plan(threeToday)
    let layout = day.layout()

    #expect(day.entries.map(\.task.id) == [TaskID("t1")])
    #expect(day.candidates.isEmpty)
    #expect(layout.slots.map { $0.end - $0.start } == [30])
    #expect(layout.slots.map(\.blockID) == [nil])
    #expect(layout.done.map(\.blockID) == [BlockID("b1"), BlockID("b2")])
  }

  @Test(
    "it is drawn next to an open block, which stays where it stands",
    .scenario("day-planning", "Next to an open block"))
  func aStretchNextToAnOpenBlock() {
    let events = [
      captured("t1", "lunch with David", lamport: 1), estimated("t1", as: 30, lamport: 2),
      entrySet("n1", task: "t1", "invite", on: "2026-10-19", lamport: 3),
      taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-19", entry: "n1", lamport: 4),
      entrySet("n2", task: "t1", "research", on: "2026-10-19", lamport: 5),
    ]
    let slots = plan(events).layout().slots

    #expect(slots.count == 2)
    #expect(slots.first { $0.blockID == BlockID("b1") }?.start == 600)
    let stretch = slots.first { $0.blockID == nil }
    #expect(stretch.map { $0.end - $0.start } == 30)
    #expect(stretch.map { $0.start < 600 || $0.start >= 660 } == true)
    #expect(Set(slots.map(\.id)).count == 2)
  }

  @Test(
    "a block made for it takes the stretch's place",
    .scenario("day-planning", "A block replaces the stretch"))
  func aBlockReplacesTheStretch() {
    let slots = plan(
      threeToday + [taskBlockSet("b3", task: "t1", 720, 750, on: "2026-10-19", entry: "n3", lamport: 10)]
    )
    .layout().slots

    #expect(slots.map(\.blockID) == [BlockID("b3")])
    #expect(slots.map(\.start) == [720])
  }

  @Test(
    "a task whose entry is dated another day is a candidate today, and has its stretch on that day",
    .scenario("day-planning", "An entry of another day is no stretch"))
  func anEntryOfAnotherDayIsNoStretchToday() {
    let events = [
      captured("t1", "lunch with David", lamport: 1), estimated("t1", as: 30, lamport: 2),
      entrySet("n1", task: "t1", "invite", on: "2026-10-20", lamport: 3),
    ]
    let today = plan(events)
    let tomorrow = LibraryState.replay(events).plan(for: .default, on: date("2026-10-20"), today: monday)

    #expect(today.entries.isEmpty)
    #expect(today.layout().slots.isEmpty)
    #expect(today.candidates.map(\.task.id) == [TaskID("t1")])
    #expect(tomorrow.layout().slots.map { $0.end - $0.start } == [30])
  }

  @Test(
    "several entries with no block are a stretch each, each with an identity of its own",
    .scenario("day-planning", "Next to done blocks"))
  func severalStretches() {
    let events =
      threeToday + [entrySet("n4", task: "t1", "wrap", on: "2026-10-19", lamport: 10)]
    let slots = plan(events).layout().slots

    #expect(slots.count == 2)
    #expect(Set(slots.map(\.id)).count == 2)
    #expect(slots[0].end <= slots[1].start)
  }
}
