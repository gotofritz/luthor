import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func plan(
  _ events: [EventEnvelope],
  context: String = "default",
  on day: CalendarDate = monday,
  today: CalendarDate = monday
) -> DayPlan {
  LibraryState.replay(events).plan(for: ContextID(context), on: day, today: today)
}

@Suite("When a day's tasks are listed")
struct DayTasksTests {
  @Test("an unestimated task counts at the default estimate and is flagged", .scenario("day-planning", "No estimate"))
  func anUnestimatedTaskCountsAtTheDefaultEstimateAndIsFlagged() {
    let day = plan([
      settingChanged(.defaultEstimateMinutes, to: "10", lamport: 1),
      captured("t1", "write report", lamport: 2), prioritized("t1", as: .critical, lamport: 3),
      captured("t2", "call bank", lamport: 4), estimated("t2", as: 30, lamport: 5),
      scheduled("t1", on: "2026-10-19", lamport: 6), scheduled("t2", on: "2026-10-19", lamport: 7),
    ])

    #expect(day.entries.map(\.minutes) == [10, 30])
    #expect(day.entries.map(\.isUnestimated) == [true, false])
  }

  @Test("a task scheduled for another day is not listed")
  func aTaskScheduledForAnotherDayIsNotListed() {
    let day = plan([
      captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
      scheduled("t1", on: "2026-10-20", lamport: 3),
    ])

    #expect(day.entries.isEmpty)
  }
}

@Suite("When the plan of a day is ordered")
struct DayPlanOrderTests {
  static let tasks = [
    captured("t1", "tidy desk", lamport: 1), prioritized("t1", as: .optional, lamport: 2),
    captured("t2", "call bank", lamport: 3), prioritized("t2", as: .important, lamport: 4),
    captured("t3", "write report", lamport: 5), prioritized("t3", as: .critical, lamport: 6),
    captured("t4", "plan trip", lamport: 7), estimated("t4", as: 15, lamport: 8),
    scheduled("t1", on: "2026-10-19", lamport: 9), scheduled("t2", on: "2026-10-19", lamport: 10),
    scheduled("t3", on: "2026-10-19", lamport: 11), scheduled("t4", on: "2026-10-19", lamport: 12),
  ]

  @Test(
    "without an order of my own, A comes before B before C, and no priority last",
    .scenario("day-planning", "Priority decides"))
  func withoutAnOrderOfMyOwnPriorityDecides() {
    #expect(plan(Self.tasks).entries.map(\.task.title) == ["write report", "call bank", "tidy desk", "plan trip"])
  }

  @Test("each place is explained by its priority", .scenario("day-planning", "Each place is explained"))
  func eachPlaceIsExplainedByItsPriority() {
    #expect(plan(Self.tasks).entries.map(\.reason) == ["A priority", "B priority", "C priority", "No priority"])
  }

  @Test("equal priorities follow the order of their project, then the order they were captured")
  func equalPrioritiesFollowTheirProjectThenCaptureOrder() {
    let day = plan([
      projectCreated("p1", "Move house", kind: .sequential, lamport: 1),
      captured("t1", "free task", lamport: 2), captured("t2", "pack", lamport: 3),
      captured("t3", "hire van", lamport: 4),
      moved("t3", to: "p1", lamport: 5), moved("t2", to: "p1", lamport: 6),
      prioritized("t1", as: .critical, lamport: 7), prioritized("t2", as: .critical, lamport: 8),
      prioritized("t3", as: .critical, lamport: 9),
      scheduled("t1", on: "2026-10-19", lamport: 10), scheduled("t2", on: "2026-10-19", lamport: 11),
      scheduled("t3", on: "2026-10-19", lamport: 12),
    ])

    // In the project, "hire van" was filed first; the task outside any project follows the project's.
    #expect(day.entries.map(\.task.title) == ["hire van", "pack", "free task"])
    #expect(
      day.entries.map(\.reason) == [
        "A priority, in project Move house", "A priority, in project Move house", "A priority",
      ])
  }

  @Test("an order of my own wins over priority", .scenario("day-planning", "My order wins"))
  func anOrderOfMyOwnWinsOverPriority() {
    let day = plan(Self.tasks + [planOrdered(["t1", "t4", "t2", "t3"], on: "2026-10-19", lamport: 20)])

    #expect(day.entries.map(\.task.title) == ["tidy desk", "plan trip", "call bank", "write report"])
    #expect(day.entries.map(\.reason) == Array(repeating: "Your order", count: 4))
  }

  @Test("tasks added after my order follow it, in suggested order", .scenario("day-planning", "Added after my order"))
  func tasksAddedAfterMyOrderFollowIt() {
    let day = plan(Self.tasks + [planOrdered(["t1", "t4"], on: "2026-10-19", lamport: 20)])

    #expect(day.entries.map(\.task.title) == ["tidy desk", "plan trip", "write report", "call bank"])
    #expect(day.entries.map(\.reason) == ["Your order", "Your order", "A priority", "B priority"])
  }

  @Test("an order naming tasks that are no longer in the plan skips them, and remembers them")
  func anOrderNamingTasksNoLongerInThePlanSkipsThem() {
    let events = Self.tasks + [planOrdered(["t1", "t3", "t2", "t4"], on: "2026-10-19", lamport: 20)]
    let withoutReport = events + [unscheduled("t3", lamport: 21)]
    let backAgain = withoutReport + [scheduled("t3", on: "2026-10-19", id: "schedule-again", lamport: 22)]

    #expect(plan(withoutReport).entries.map(\.task.title) == ["tidy desk", "call bank", "plan trip"])
    #expect(plan(backAgain).entries.map(\.task.title) == ["tidy desk", "write report", "call bank", "plan trip"])
  }

  @Test("an order of another day does not apply", .scenario("day-planning", "Another day's order"))
  func anOrderOfAnotherDayDoesNotApply() {
    let events = Self.tasks + [planOrdered(["t1", "t4", "t2", "t3"], on: "2026-10-20", lamport: 20)]

    #expect(plan(events).entries.map(\.task.title) == ["write report", "call bank", "tidy desk", "plan trip"])
  }

  @Test("a task named twice in an order takes its first place")
  func aTaskNamedTwiceInAnOrderTakesItsFirstPlace() {
    let day = plan(Self.tasks + [planOrdered(["t4", "t1", "t4"], on: "2026-10-19", lamport: 20)])

    #expect(Array(day.entries.map(\.task.title).prefix(2)) == ["plan trip", "tidy desk"])
    #expect(day.entries.count == 4)
  }
}

@Suite("When the candidates for a day are listed")
struct DayCandidateTests {
  static let tasks = [
    captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
    captured("t2", "call bank", lamport: 3), estimated("t2", as: 30, lamport: 4),
  ]

  @Test("clarified open tasks are candidates, the most urgent first", .scenario("day-planning", "Clarified tasks"))
  func clarifiedOpenTasksAreCandidates() {
    let tidyDesk = [captured("t3", "tidy desk", lamport: 5), prioritized("t3", as: .optional, lamport: 6)]
    let day = plan(Self.tasks + tidyDesk)

    #expect(day.candidates.map(\.task.title) == ["write report", "tidy desk", "call bank"])
    #expect(day.candidates.map(\.minutes) == [5, 5, 30])
  }

  @Test("a task still in the inbox is not a candidate until it is clarified", .scenario("day-planning", "The Inbox"))
  func aTaskInTheInboxIsNotACandidate() {
    let day = plan(Self.tasks + [captured("t3", "something", lamport: 5)])

    #expect(day.candidates.map(\.task.title) == ["write report", "call bank"])
  }

  @Test(
    "a someday task is a candidate after every task with another priority",
    .scenario("day-planning", "A someday task is a candidate"))
  func aSomedayTaskIsACandidateLast() {
    let day = plan(Self.tasks + [prioritized("t1", as: .someday, lamport: 5)])

    #expect(day.candidates.map(\.task.title) == ["call bank", "write report"])
    #expect(day.candidates.map(\.reason) == ["No priority", "Someday"])
  }

  @Test(
    "a someday task of a parallel project is a candidate, last",
    .scenario("day-planning", "A someday task in a project"))
  func aSomedayTaskOfAParallelProjectIsACandidate() {
    let day = plan(
      Self.tasks + [
        projectCreated("p1", "Move house", kind: .parallel, lamport: 5),
        captured("t3", "sell sofa", lamport: 6), moved("t3", to: "p1", lamport: 7),
        prioritized("t3", as: .someday, lamport: 8),
      ])

    #expect(day.candidates.map(\.task.title) == ["write report", "call bank", "sell sofa"])
  }

  @Test(
    "a someday task that heads a sequential project is a candidate, and the task behind it is not",
    .scenario("day-planning", "A someday task in a project"))
  func aSomedayTaskHeadingASequentialProjectIsACandidate() {
    let day = plan([
      projectCreated("p1", "Move house", kind: .sequential, lamport: 1),
      captured("t1", "hire van", lamport: 2), captured("t2", "pack", lamport: 3),
      moved("t1", to: "p1", lamport: 4), moved("t2", to: "p1", lamport: 5),
      prioritized("t1", as: .someday, lamport: 6),
    ])

    #expect(day.candidates.map(\.task.title) == ["hire van"])
  }

  @Test(
    "a someday task behind the head of a sequential project is not a candidate",
    .scenario("day-planning", "A someday task in a project"))
  func aSomedayTaskBehindASequentialHeadIsNotACandidate() {
    let day = plan([
      projectCreated("p1", "Move house", kind: .sequential, lamport: 1),
      captured("t1", "hire van", lamport: 2), captured("t2", "pack", lamport: 3),
      moved("t1", to: "p1", lamport: 4), moved("t2", to: "p1", lamport: 5),
      prioritized("t2", as: .someday, lamport: 6),
    ])

    #expect(day.candidates.map(\.task.title) == ["hire van"])
  }

  @Test("a task already in the day's plan is not a candidate", .scenario("day-planning", "Already planned"))
  func aTaskAlreadyInThePlanIsNotACandidate() {
    let day = plan(Self.tasks + [scheduled("t1", on: "2026-10-19", lamport: 5)])

    #expect(day.entries.map(\.task.title) == ["write report"])
    #expect(day.candidates.map(\.task.title) == ["call bank"])
  }

  @Test(
    "a task planned for another day is a candidate, at the bottom, to pull forward",
    .scenario("day-planning", "Planned for another day"))
  func aTaskPlannedForAnotherDayIsACandidate() {
    let day = plan(Self.tasks + [scheduled("t1", on: "2026-10-20", lamport: 5)])

    #expect(day.candidates.map(\.task.title) == ["call bank", "write report"])
  }

  @Test(
    "only the next actions of a sequential project are candidates", .scenario("day-planning", "A sequential project"))
  func onlyTheNextActionsOfASequentialProjectAreCandidates() {
    let day = plan([
      projectCreated("p1", "Move house", kind: .sequential, lamport: 1),
      captured("t1", "hire van", lamport: 2), captured("t2", "pack", lamport: 3),
      moved("t1", to: "p1", lamport: 4), moved("t2", to: "p1", lamport: 5),
    ])

    #expect(day.candidates.map(\.task.title) == ["hire van"])
  }

  @Test(
    "a delegated task is not a candidate until its follow-up date",
    .scenario("day-planning", "Back on the follow-up date"))
  func aDelegatedTaskIsNotACandidateUntilItsFollowUpDate() {
    let events = Self.tasks + [delegated("t2", to: "Sam", followUp: "2026-10-21", lamport: 5)]

    #expect(plan(events, today: date("2026-10-19")).candidates.map(\.task.title) == ["write report"])
    #expect(plan(events, today: date("2026-10-20")).candidates.map(\.task.title) == ["write report"])
    #expect(plan(events, today: date("2026-10-21")).candidates.map(\.task.title) == ["write report", "call bank"])
  }

  @Test(
    "a delegated task without a follow-up date stays out until it is reclaimed",
    .scenario("day-planning", "No follow-up"))
  func aDelegatedTaskWithoutAFollowUpStaysOutUntilReclaimed() {
    let events = Self.tasks + [delegated("t2", to: "Sam", lamport: 5)]

    #expect(plan(events, today: date("2030-01-01")).candidates.map(\.task.title) == ["write report"])
    #expect(plan(events + [reclaimed("t2", lamport: 6)]).candidates.map(\.task.title) == ["write report", "call bank"])
  }

  @Test("candidates of another context never show", .scenario("day-planning", "Another context"))
  func candidatesOfAnotherContextNeverShow() {
    let events = [contextCreated("work", "Work", lamport: 1)] + Self.tasks

    #expect(plan(events, context: "work").candidates.isEmpty)
    #expect(plan(events, context: "work").entries.isEmpty)
  }
}

@Suite("When the tasks waited for are listed")
struct WaitingForTests {
  static let log = [
    captured("t1", "get quote", lamport: 1), captured("t2", "book venue", lamport: 2),
    captured("t3", "send invoice", lamport: 3),
    delegated("t2", to: "Kim", since: "2026-10-18", followUp: "2026-10-20", lamport: 4),
    delegated("t1", to: "Sam", since: "2026-10-19", lamport: 5),
  ]

  @Test(
    "each shows who has it and since when, the longest wait first",
    .scenario("day-planning", "Waiting for lists who and since when"))
  func eachShowsWhoAndSinceWhen() {
    let waiting = LibraryState.replay(Self.log).waitingFor(in: .default, today: date("2026-10-19"))

    #expect(waiting.map(\.task.title) == ["book venue", "get quote"])
    #expect(waiting.map(\.delegation.person) == ["Kim", "Sam"])
    #expect(waiting.map(\.delegation.since) == [date("2026-10-18"), date("2026-10-19")])
  }

  @Test("a follow-up date that has come is flagged")
  func aFollowUpDateThatHasComeIsFlagged() {
    let state = LibraryState.replay(Self.log)

    #expect(state.waitingFor(in: .default, today: date("2026-10-19")).map(\.isFollowUpDue) == [false, false])
    #expect(state.waitingFor(in: .default, today: date("2026-10-20")).map(\.isFollowUpDue) == [true, false])
  }

  @Test("a reclaimed or completed task is no longer waited for")
  func aReclaimedOrCompletedTaskIsNoLongerWaitedFor() {
    let state = LibraryState.replay(Self.log + [reclaimed("t1", lamport: 6), completed("t2", lamport: 7)])

    #expect(state.waitingFor(in: .default, today: date("2026-10-19")).isEmpty)
  }

  @Test("only the context's own delegations show")
  func onlyTheContextsOwnDelegationsShow() {
    let state = LibraryState.replay([contextCreated("work", "Work", lamport: 0)] + Self.log)

    #expect(state.waitingFor(in: ContextID("work"), today: date("2026-10-19")).isEmpty)
  }
}
