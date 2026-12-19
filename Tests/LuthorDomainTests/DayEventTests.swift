import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private let tasks = [
  captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
  estimated("t1", as: 60, lamport: 3), scheduled("t1", on: "2026-10-19", lamport: 4),
]

private func plan(_ events: [EventEnvelope]) -> DayPlan {
  LibraryState.replay(tasks + events).plan(for: .default, on: monday, today: monday)
}

@Suite("When a day has imported calendar events")
struct DayEventTests {
  @Test("the plan lists the timed events of the day, earliest first, and not another day's")
  func thePlanListsTheDaysEvents() {
    let result = plan([
      calendarEventImported("b", "Review", on: "2026-10-19", from: 800, to: 860, lamport: 5),
      calendarEventImported("a", "Standup", on: "2026-10-19", from: 540, to: 570, lamport: 6),
      calendarEventImported("c", "Other day", on: "2026-10-20", from: 540, to: 570, lamport: 7),
    ])

    #expect(result.events.map(\.title) == ["Standup", "Review"])
    #expect(result.events.map(\.start) == [540, 800])
    #expect(result.events.map(\.end) == [570, 860])
  }

  @Test("an event of whole days is listed apart, on each day it covers")
  func wholeDayEventsAreListedApart() {
    let result = plan([calendarEventImported("o", "Offsite", on: "2026-10-18", endDay: "2026-10-20", lamport: 5)])

    #expect(result.allDayEvents.map(\.title) == ["Offsite"])
    #expect(result.events.isEmpty)
  }

  @Test("an event that runs over midnight is cut at the edges of the day")
  func eventsAreCutAtMidnight() {
    let overnight = plan([
      calendarEventImported("n", "Flight", on: "2026-10-18", from: 1320, to: 60, endDay: "2026-10-19", lamport: 5)
    ])
    let leaving = plan([
      calendarEventImported("n", "Flight", on: "2026-10-19", from: 1320, to: 60, endDay: "2026-10-20", lamport: 5)
    ])

    #expect(overnight.events.map(\.start) == [0] && overnight.events.map(\.end) == [60])
    #expect(leaving.events.map(\.start) == [1320] && leaving.events.map(\.end) == [1440])
  }

  @Test("an event of another context is not listed")
  func otherContextsEventsAreNotListed() {
    let result = plan([
      contextCreated("work", "Work", lamport: 5),
      calendarEventImported("w", "Work thing", on: "2026-10-19", from: 540, to: 570, context: "work", lamport: 6),
    ])

    #expect(result.events.isEmpty)
  }

  @Test("a task that would start in an event goes after it")
  func tasksGoRoundEvents() {
    let result = plan([calendarEventImported("a", "Standup", on: "2026-10-19", from: 540, to: 630, lamport: 5)])

    #expect(result.layout().slots.map(\.start) == [630])
    #expect(result.layout().events.map(\.start) == [540])
  }

  @Test(
    "a task dropped on an event leaves the event where it is and lands after it", .scenario("blocks", "Round an event"))
  func theEventDoesNotMove() {
    let result = plan([calendarEventImported("a", "Standup", on: "2026-10-19", from: 600, to: 660, lamport: 5)])

    let layout = result.layout(moving: TaskID("t1"), to: 610)

    #expect(layout.events.map(\.start) == [600])
    #expect(layout.slots.map(\.start) == [660])
  }

  @Test("a block of untracked time under an event is pushed after it")
  func blocksGoRoundEvents() {
    let result = plan([
      calendarEventImported("a", "Standup", on: "2026-10-19", from: 720, to: 780, lamport: 5),
      blockSet("b1", "Lunch", 720, 780, on: "2026-10-19", lamport: 6),
    ])

    #expect(result.layout().blocks.map(\.start) == [780])
  }
}
