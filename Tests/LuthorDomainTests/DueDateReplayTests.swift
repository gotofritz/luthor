import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a task is given a due date")
struct DueDateReplayTests {
  static let base = [captured("t1", "pay tax", lamport: 1)]

  @Test("it has a hard deadline on that day", .scenario("due-and-start-dates", "A hard deadline"))
  func itHasAHardDeadlineOnThatDay() {
    let state = LibraryState.replay(Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2)])

    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: true))
  }

  @Test("it can be a target date instead", .scenario("due-and-start-dates", "A target date"))
  func itCanBeATargetDateInstead() {
    let state = LibraryState.replay(Self.base + [dueSet("t1", on: "2026-10-23", hard: false, lamport: 2)])

    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: false))
  }

  @Test(
    "it can carry a time of day, which a due date without one lacks",
    .scenario("due-and-start-dates", "A time is kept with the date"))
  func itCanCarryATimeOfDay() {
    let state = LibraryState.replay(
      Self.base + [dueSet("t1", on: "2026-10-23", minute: 14 * 60 + 30, lamport: 2)])

    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: true, minute: 870))
    #expect(
      DueDate(date: date("2026-10-23"), isHard: true) != DueDate(date: date("2026-10-23"), isHard: true, minute: 870))
  }

  @Test("a due date with no time is due at 09:00", .scenario("due-and-start-dates", "A time is kept with the date"))
  func aDueDateWithNoTimeIsDueAtNine() {
    let state = LibraryState.replay(Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2)])

    #expect(state.dueDate(of: TaskID("t1"))?.timeOfDay == 9 * 60)
    #expect(DueDate(date: date("2026-10-23"), isHard: true, minute: 870).timeOfDay == 870)
  }

  @Test("a time of day outside the day is left out and the date stays")
  func aTimeOutsideTheDayIsLeftOut() {
    let state = LibraryState.replay(Self.base + [dueSet("t1", on: "2026-10-23", minute: 24 * 60, lamport: 2)])

    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: true))
  }

  @Test("a task with none has no due date")
  func aTaskWithNoneHasNoDueDate() {
    #expect(LibraryState.replay(Self.base).dueDate(of: TaskID("t1")) == nil)
  }

  @Test(
    "setting it again replaces it, and the task stays one task",
    .scenario("due-and-start-dates", "Replaced and cleared"))
  func settingItAgainReplacesIt() {
    let state = LibraryState.replay(
      Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2), dueSet("t1", on: "2026-10-30", hard: false, lamport: 3)])

    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-30"), isHard: false))
    #expect(state.context(.default).openTasks == [item("t1", "pay tax")])
  }

  @Test("clearing it removes it", .scenario("due-and-start-dates", "Replaced and cleared"))
  func clearingItRemovesIt() {
    let state = LibraryState.replay(
      Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2), dueSet("t1", on: nil, lamport: 3)])

    #expect(state.dueDate(of: TaskID("t1")) == nil)
  }

  @Test("a task that is not open is ignored")
  func aTaskThatIsNotOpenIsIgnored() {
    let state = LibraryState.replay([dueSet("t9", on: "2026-10-23", lamport: 1)])

    #expect(state.dueDate(of: TaskID("t9")) == nil)
  }

  @Test("it never plans the task for a day", .scenario("due-and-start-dates", "Never planned by a due date"))
  func itNeverPlansTheTaskForADay() {
    let state = LibraryState.replay(Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2)])

    #expect(state.scheduledDate(of: TaskID("t1")) == nil)
  }

  @Test(
    "a completed task is no longer open, and reopening it brings its due date back",
    .scenario("due-and-start-dates", "Kept through completion"))
  func reopeningBringsTheDueDateBack() {
    let events = Self.base + [dueSet("t1", on: "2026-10-23", lamport: 2), completed("t1", lamport: 3)]
    let done = LibraryState.replay(events)
    let reopenedState = LibraryState.replay(events + [reopened("t1", lamport: 4)])

    #expect(done.context(.default).openTasks.isEmpty)
    #expect(reopenedState.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: true))
  }

  @Test("the same events in any arrival order give the same state")
  func theSameEventsInAnyArrivalOrderGiveTheSameState() {
    let events =
      Self.base + [
        dueSet("t1", on: "2026-10-23", lamport: 2), dueSet("t1", on: "2026-10-30", hard: false, lamport: 3),
      ]

    #expect(LibraryState.replay(events) == LibraryState.replay(events.reversed()))
  }
}
