import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func plan(_ events: [EventEnvelope], on day: CalendarDate = monday) -> DayPlan {
  LibraryState.replay(events).plan(for: .default, on: day, today: monday)
}

/// A clarified task, so it is a candidate unless something holds it back.
private let task = [captured("t1", "pay tax", lamport: 1), prioritized("t1", as: .important, lamport: 2)]

@Suite("When an old log holds a task back until a start date")
struct DeferUntilReplayTests {
  @Test(
    "the start date is read and ignored: the task is a candidate before that day",
    .scenario("due-and-start-dates", "The card"))
  func theStartDateIsIgnored() {
    let candidates = plan(task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)]).candidates

    #expect(candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("the tasks of a project with a start date are candidates too")
  func theTasksOfAProjectAreCandidates() {
    let events = [
      projectCreated("p1", "taxes", lamport: 1), captured("t1", "pay tax", lamport: 2),
      moved("t1", to: "p1", lamport: 3), prioritized("t1", as: .important, lamport: 4),
      deferUntilSet("p1", on: "2026-10-21", lamport: 5),
    ]

    #expect(plan(events).candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("a start date for an item that is not there is read and leaves the state as it was")
  func aStartDateForAMissingItem() {
    let with = LibraryState.replay(task + [deferUntilSet("t9", on: "2026-10-21", lamport: 3)])

    #expect(with.export() == LibraryState.replay(task).export())
    #expect(with.ignoredEvents.isEmpty)
  }
}
