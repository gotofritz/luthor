import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func days(
  _ events: [EventEnvelope], context: String = "default", from start: String = "2026-10-19", count: Int = 7
) -> [CalendarDay] {
  LibraryState.replay(events).calendar(for: ContextID(context), from: date(start), days: count)
}

private func entries(_ events: [EventEnvelope], context: String = "default", on day: String) -> [CalendarEntry] {
  LibraryState.replay(events).calendarEntries(for: ContextID(context), on: date(day), today: monday)
}

private let tasks = [
  captured("t1", "pay tax", lamport: 1), captured("t2", "write report", lamport: 1),
  captured("t3", "call bank", lamport: 1),
]

@Suite("When the calendar lists days")
struct CalendarDayListTests {
  @Test("it lists that many days in a row from the first", .scenario("calendar-view", "A run of days"))
  func itListsThatManyDaysInARow() {
    let listed = days([], from: "2026-10-29", count: 5)

    #expect(listed.map(\.date) == ["2026-10-29", "2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02"].map(date))
  }

  @Test("no days, or a negative number of them, is an empty list", .scenario("calendar-view", "No days"))
  func noDaysIsAnEmptyList() {
    #expect(days([], count: 0).isEmpty)
    #expect(days([], count: -3).isEmpty)
  }

  @Test("a day with nothing planned or due has no marks", .scenario("calendar-view", "No marks"))
  func aDayWithNothingHasNoMarks() {
    let listed = days(tasks)

    #expect(listed.allSatisfy { !$0.hasTasks })
    #expect(listed.allSatisfy { $0.plannedCount == 0 && $0.dueCount == 0 })
  }

  @Test("a day shows how many tasks are planned for it", .scenario("calendar-view", "Planned"))
  func aDayShowsHowManyTasksArePlannedForIt() {
    let listed = days(tasks + [scheduled("t1", on: "2026-10-20"), scheduled("t2", on: "2026-10-20")])

    #expect(listed.map(\.plannedCount) == [0, 2, 0, 0, 0, 0, 0])
    #expect(listed.map(\.dueCount) == [0, 0, 0, 0, 0, 0, 0])
    #expect(listed[1].hasTasks)
  }

  @Test("a day shows how many tasks are due on it, hard or target", .scenario("calendar-view", "Due"))
  func aDayShowsHowManyTasksAreDueOnIt() {
    let listed = days(tasks + [dueSet("t1", on: "2026-10-22"), dueSet("t2", on: "2026-10-22", hard: false)])

    #expect(listed.map(\.dueCount) == [0, 0, 0, 2, 0, 0, 0])
    #expect(listed.map(\.plannedCount) == [0, 0, 0, 0, 0, 0, 0])
    #expect(listed[3].hasTasks)
  }

  @Test("planned and due are counted apart on the same day", .scenario("calendar-view", "Planned and due apart"))
  func plannedAndDueAreCountedApart() {
    let listed = days(tasks + [scheduled("t1", on: "2026-10-21"), dueSet("t2", on: "2026-10-21")])

    #expect(listed[2].plannedCount == 1)
    #expect(listed[2].dueCount == 1)
  }

  @Test("days outside the list are not counted", .scenario("calendar-view", "Days outside the list"))
  func daysOutsideTheListAreNotCounted() {
    let listed = days(tasks + [scheduled("t1", on: "2026-10-18"), dueSet("t2", on: "2026-10-26")])

    #expect(listed.allSatisfy { !$0.hasTasks })
  }

  @Test("another context's tasks leave the days alone", .scenario("calendar-view", "Another context's tasks"))
  func anotherContextsTasksLeaveTheDaysAlone() {
    let events =
      tasks + [
        captured("w1", "ship release", context: "work", lamport: 1), scheduled("w1", on: "2026-10-20"),
        dueSet("w1", on: "2026-10-21"),
      ]

    #expect(days(events).allSatisfy { !$0.hasTasks })
    #expect(days(events, context: "work").map(\.hasTasks) == [false, true, true, false, false, false, false])
  }

  @Test("a completed or dropped task leaves its days", .scenario("calendar-view", "Completed and dropped tasks"))
  func aCompletedOrDroppedTaskLeavesItsDays() {
    let events =
      tasks + [
        scheduled("t1", on: "2026-10-20"), dueSet("t1", on: "2026-10-21"), completed("t1", lamport: 5),
        scheduled("t2", on: "2026-10-20"), dueSet("t2", on: "2026-10-21"), dropped("t2", lamport: 6),
      ]

    #expect(days(events).allSatisfy { !$0.hasTasks })
  }

  @Test(
    "a task moved to another day is counted on the new one only",
    .scenario("calendar-view", "A task moved to another day"))
  func aTaskMovedToAnotherDayIsCountedOnTheNewOneOnly() {
    let events = tasks + [scheduled("t1", on: "2026-10-20"), scheduled("t1", on: "2026-10-22", lamport: 5)]

    #expect(days(events).map(\.plannedCount) == [0, 0, 0, 1, 0, 0, 0])
  }
}

@Suite("When a day is picked on the calendar")
struct CalendarEntriesTests {
  @Test("a day with nothing lists nothing", .scenario("calendar-view", "Nothing on the day"))
  func aDayWithNothingListsNothing() {
    #expect(entries(tasks, on: "2026-10-20").isEmpty)
  }

  @Test("the tasks planned for the day come in plan order", .scenario("calendar-view", "In plan order"))
  func theTasksPlannedForTheDayComeInPlanOrder() {
    let events =
      tasks + [
        prioritized("t1", as: .important), prioritized("t2", as: .critical), scheduled("t1", on: "2026-10-20"),
        scheduled("t2", on: "2026-10-20"),
      ]

    let listed = entries(events, on: "2026-10-20")

    #expect(listed.map(\.task.title) == ["write report", "pay tax"])
    #expect(listed.allSatisfy { $0.isPlanned && $0.due == nil })
  }

  @Test(
    "a task due on the day but planned for none is listed after the planned ones",
    .scenario("calendar-view", "Due but not planned"))
  func aTaskDueButNotPlannedIsListedAfterThePlannedOnes() {
    let events =
      tasks + [
        scheduled("t3", on: "2026-10-22"), dueSet("t1", on: "2026-10-22"),
        dueSet("t2", on: "2026-10-22", hard: false),
      ]

    let listed = entries(events, on: "2026-10-22")

    #expect(listed.map(\.task.title) == ["call bank", "pay tax", "write report"])
    #expect(listed.map(\.isPlanned) == [true, false, false])
    let hard = DueDate(date: date("2026-10-22"), isHard: true)
    let target = DueDate(date: date("2026-10-22"), isHard: false)
    #expect(listed.map(\.due) == [nil, hard, target])
  }

  @Test("a task planned and due on the day is listed once, as both", .scenario("calendar-view", "Planned and due"))
  func aTaskPlannedAndDueIsListedOnce() {
    let listed = entries(tasks + [scheduled("t1", on: "2026-10-22"), dueSet("t1", on: "2026-10-22")], on: "2026-10-22")

    #expect(listed.count == 1)
    #expect(listed.first?.isPlanned == true)
    #expect(listed.first?.due == DueDate(date: date("2026-10-22"), isHard: true))
  }

  @Test(
    "a task planned for the day that is due on another is not shown as due",
    .scenario("calendar-view", "Due on another day"))
  func aTaskDueOnAnotherDayIsNotShownAsDue() {
    let listed = entries(tasks + [scheduled("t1", on: "2026-10-20"), dueSet("t1", on: "2026-10-25")], on: "2026-10-20")

    #expect(listed.first?.due == nil)
  }

  @Test("another context's tasks are not listed", .scenario("calendar-view", "Other contexts are not listed"))
  func anotherContextsTasksAreNotListed() {
    let events =
      tasks + [
        captured("w1", "ship release", context: "work", lamport: 1), scheduled("w1", on: "2026-10-20"),
        dueSet("w1", on: "2026-10-20"),
      ]

    #expect(entries(events, on: "2026-10-20").isEmpty)
    #expect(entries(events, context: "work", on: "2026-10-20").map(\.task.title) == ["ship release"])
  }
}

@Suite("When a task is waiting for someone")
struct CalendarFollowUpTests {
  @Test(
    "its follow-up day is marked on the calendar without planning it",
    .scenario("calendar-view", "The follow-up day is marked"))
  func theFollowUpDayIsMarked() {
    let listed = days(tasks + [delegated("t1", to: "Sam", followUp: "2026-10-22")])

    #expect(listed.map(\.followUpCount) == [0, 0, 0, 1, 0, 0, 0])
    #expect(listed.map(\.plannedCount) == [0, 0, 0, 0, 0, 0, 0])
    #expect(listed[3].hasTasks)
  }

  @Test("a delegation with no follow-up day marks nothing", .scenario("calendar-view", "No follow-up day"))
  func noFollowUpMarksNothing() {
    let listed = days(tasks + [delegated("t1", to: "Sam")])

    #expect(listed.allSatisfy { $0.followUpCount == 0 && !$0.hasTasks })
  }

  @Test("the day lists the task as a follow-up, not as planned", .scenario("calendar-view", "Listed as a follow-up"))
  func theDayListsTheTaskAsAFollowUp() {
    let listed = entries(tasks + [delegated("t1", to: "Sam", followUp: "2026-10-22")], on: "2026-10-22")

    #expect(listed.map(\.task.id.rawValue) == ["t1"])
    #expect(listed.map(\.isPlanned) == [false])
    #expect(listed.map(\.followUp?.person) == ["Sam"])
  }

  @Test(
    "a task that is also due that day is listed once", .scenario("calendar-view", "Due as well"),
    .scenario("calendar-view", "A due task is listed once"))
  func aDueTaskIsListedOnce() {
    let listed = entries(
      tasks + [delegated("t1", to: "Sam", followUp: "2026-10-22"), dueSet("t1", on: "2026-10-22")], on: "2026-10-22")

    #expect(listed.count == 1)
    #expect(listed.first?.followUp != nil && listed.first?.due != nil)
  }
}

@Suite("When the calendar counts only the items that are wanted")
struct CalendarIncludingTests {
  private let events =
    tasks + [
      scheduled("t1", on: "2026-10-20", lamport: 2), scheduled("t2", on: "2026-10-20", lamport: 2),
      dueSet("t2", on: "2026-10-22", lamport: 2), dueSet("t3", on: "2026-10-22", lamport: 2),
    ]

  @Test("planned and due counts leave out the items that are not wanted", .scenario("calendar-view", "Unwanted items"))
  func countsLeaveOutTheItemsThatAreNotWanted() throws {
    let listed = LibraryState.replay(events).calendar(
      for: .default, from: monday, days: 7, including: { $0 == TaskID("t2") })

    let twentieth = try #require(listed.first { $0.date == date("2026-10-20") })
    let twentySecond = try #require(listed.first { $0.date == date("2026-10-22") })
    #expect(twentieth.plannedCount == 1)
    #expect(twentySecond.dueCount == 1)
  }

  @Test(
    "a day that has only items that are not wanted is no longer marked",
    .scenario("calendar-view", "Only unwanted items"))
  func aDayWithOnlyUnwantedItemsIsNotMarked() {
    let listed = LibraryState.replay(events).calendar(
      for: .default, from: monday, days: 7, including: { $0 == TaskID("t3") })

    #expect(listed.filter(\.hasTasks).map(\.date) == [date("2026-10-22")])
  }
}
