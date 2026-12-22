import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")

private func doneIDs(_ events: [EventEnvelope], on day: CalendarDate = monday) -> [TaskID] {
  LibraryState.replay(events).plan(for: .default, on: day, today: monday).doneItems.map(\.id)
}

@Suite("When work was done on the day shown")
struct DoneItemsTests {
  @Test(
    "a task completed that day is among the done items",
    .scenario("day-planning", "Completed that day"))
  func completedThatDay() {
    let events = [
      captured("t1", "write report", lamport: 1), captured("t2", "call Ana", lamport: 2),
      completed("t1", on: "2026-10-19", lamport: 3),
    ]

    #expect(doneIDs(events) == [TaskID("t1")])
  }

  @Test(
    "an open task with a ticked block that day is among them, and once however many blocks",
    .scenario("day-planning", "A ticked block"))
  func aTickedBlock() {
    let events = [
      captured("t1", "lunch with David", lamport: 1),
      entrySet("n1", task: "t1", "invite", done: true, on: "2026-10-19", at: 540, minutes: 30, lamport: 2),
      taskBlockSet("b1", task: "t1", 540, 570, on: "2026-10-19", entry: "n1", lamport: 3),
      blockTicked("b1", lamport: 4),
      entrySet("n2", task: "t1", "research", done: true, on: "2026-10-19", at: 600, minutes: 30, lamport: 5),
      taskBlockSet("b2", task: "t1", 600, 630, on: "2026-10-19", entry: "n2", lamport: 6),
      blockTicked("b2", lamport: 7),
    ]

    #expect(doneIDs(events) == [TaskID("t1")])
  }

  @Test(
    "an open block that is not ticked is not done",
    .scenario("day-planning", "A ticked block"))
  func anOpenBlockIsNotDone() {
    let events = [
      captured("t1", "write report", lamport: 1),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 2),
    ]

    #expect(doneIDs(events).isEmpty)
  }

  @Test(
    "another day holds what was done on that day",
    .scenario("day-planning", "Another day"))
  func anotherDay() {
    let events = [
      captured("t1", "write report", lamport: 1), captured("t2", "call Ana", lamport: 2),
      completed("t1", on: "2026-10-19", lamport: 3), completed("t2", on: "2026-10-20", lamport: 4),
    ]

    #expect(doneIDs(events, on: tuesday) == [TaskID("t2")])
    #expect(doneIDs(events, on: monday) == [TaskID("t1")])
  }

  @Test(
    "nothing done, nothing listed",
    .scenario("day-planning", "Nothing done"))
  func nothingDone() {
    #expect(doneIDs([captured("t1", "write report", lamport: 1)]).isEmpty)
  }

  @Test("a dropped task is not done work")
  func aDroppedTaskIsNotDone() {
    let events = [captured("t1", "write report", lamport: 1), dropped("t1", lamport: 2)]

    #expect(doneIDs(events).isEmpty)
  }
}
