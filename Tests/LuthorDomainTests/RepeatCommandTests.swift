import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let weekly = RepeatRule(every: 1, unit: .week)
private let monday = date("2026-10-19")
private let friday = date("2026-10-23")
private let nextID = TaskID.recurring(after: TaskID("t1")).rawValue

/// A weekly task due on Monday 2026-10-19; the lamport counter is 3.
private let routine = [
  captured("t1", "water plants", lamport: 1),
  dueSet("t1", on: "2026-10-19", lamport: 2),
  repeatSet("t1", weekly, lamport: 3),
  entrySet("n0", task: "t1", "-", done: false, on: "2026-10-19", lamport: 3),
]

@Suite("When a repeat is set by command")
struct SetRepeatCommandTests {
  static let plain = [captured("t1", "water plants", lamport: 1), dueSet("t1", on: "2026-10-19", lamport: 2)]

  @Test("it writes a TaskRepeatSet and the entry of the next occurrence, which is the day it is planned for")
  func itWritesOneTaskRepeatSet() throws {
    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: friday, log: Self.plain)

    #expect(events.first == repeatSet("t1", weekly, id: "id-1", lamport: 3))
    #expect(events.count == 2)
    let state = LibraryState.replay(Self.plain + events)
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-30")])
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-30"))
    #expect(state.dueDate(of: TaskID("t1"))?.date == monday)
  }

  @Test(
    "with no day passed in, a task with no due date is not given one",
    .scenario("repeating-tasks", "Repeat without a due date"))
  func noDayPassedInGivesNoDueDate() throws {
    let log = [captured("t1", "water plants", lamport: 1)]

    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: nil, log: log)

    #expect(events == [repeatSet("t1", weekly, id: "id-1", lamport: 2)])
  }

  @Test(
    "a task planned for no day has its first occurrence on the first date the rule gives after today",
    .scenario("repeating-tasks", "A repeat on an unplanned task"))
  func aTaskWithNoDayStartsAfterToday() throws {
    let log = [captured("t1", "water plants", lamport: 1)]

    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: friday, log: log)

    #expect(events.first == repeatSet("t1", weekly, id: "id-1", lamport: 2))
    #expect(!events.contains { if case .taskDueSet = $0.payload { true } else { false } })
    #expect(LibraryState.replay(log + events).entries(of: TaskID("t1")).map(\.date) == [date("2026-10-30")])
  }

  @Test("a task that has a due date keeps it, whatever the day passed in")
  func aTaskThatHasADueDateKeepsIt() throws {
    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: friday, log: Self.plain)

    #expect(!events.contains { if case .taskDueSet = $0.payload { true } else { false } })
  }

  @Test("setting the rule the task has writes nothing")
  func settingTheRuleTheTaskHasWritesNothing() throws {
    #expect(try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: friday, log: routine) == [])
  }

  @Test("the rule the task has but no entry still gets the entry of its next occurrence")
  func theRuleTheTaskHasButNoEntryStillGetsOne() throws {
    let log = [captured("t1", "water plants", lamport: 1), repeatSet("t1", weekly, lamport: 2)]

    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, today: friday, log: log)

    #expect(events.count == 1)
    #expect(LibraryState.replay(log + events).entries(of: TaskID("t1")).map(\.date) == [date("2026-10-30")])
  }

  @Test("changing the rule writes the new one")
  func changingTheRuleWritesTheNewOne() throws {
    let daily = RepeatRule(every: 1, unit: .day)

    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: daily, today: friday, log: routine)

    #expect(events.first == repeatSet("t1", daily, id: "id-1", lamport: 4))
    #expect(LibraryState.replay(routine + events).scheduledDate(of: TaskID("t1")) == monday)
  }

  @Test("clearing it writes a TaskRepeatSet with no rule, and nothing for a task that repeats not")
  func clearingItWritesATaskRepeatSetWithNoRule() throws {
    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: nil, today: friday, log: routine)

    #expect(events == [repeatSet("t1", nil, id: "id-1", lamport: 4)])
    #expect(try makeCommands().setRepeat(taskID: TaskID("t1"), to: nil, today: friday, log: Self.plain) == [])
  }

  @Test("clearing it does not give a task a due date")
  func clearingItDoesNotGiveATaskADueDate() throws {
    let events = try makeCommands().setRepeat(
      taskID: TaskID("t1"), to: nil, today: friday, log: [captured("t1", "water plants", lamport: 1)])

    #expect(events == [])
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().setRepeat(taskID: TaskID("t9"), to: weekly, today: friday, log: Self.plain)
    }
  }
}

/// A weekly project due on Monday 2026-10-19: a repeating project is still copied when it is done, while a
/// repeating task is a series (see `SeriesCommandTests`).
private let projectRoutine = [
  projectCreated("t1", "water plants", lamport: 1),
  dueSet("t1", on: "2026-10-19", lamport: 2),
  repeatSet("t1", weekly, lamport: 3),
]

@Suite("When a repeating project is completed by command")
struct CompleteRepeatingCommandTests {
  @Test(
    "it writes the completion, then the next task with the next due date",
    .scenario("repeating-tasks", "Completed, then the next"))
  func itWritesTheCompletionThenTheNextTask() throws {
    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: projectRoutine)

    #expect(
      events == [
        completed("t1", id: "id-1", on: "2026-10-19", lamport: 4),
        recurred("t1", as: nextID, due: "2026-10-26", id: "id-2", lamport: 5),
      ])
  }

  @Test("completed late, the next due date is still after today")
  func completedLateTheNextDueDateIsStillAfterToday() throws {
    let events = try makeCommands().complete(taskID: TaskID("t1"), today: date("2026-11-04"), log: projectRoutine)

    #expect(events.last == recurred("t1", as: nextID, due: "2026-11-09", id: "id-2", lamport: 5))
  }

  @Test("counted from completion, the next due date is a week after the day it is done")
  func countedFromCompletionTheNextDueDateIsAWeekAfterTheDayItIsDone() throws {
    let after = RepeatRule(every: 1, unit: .week, afterCompletion: true)
    let log = [
      projectCreated("t1", "water plants", lamport: 1), dueSet("t1", on: "2026-10-19", lamport: 2),
      repeatSet("t1", after),
    ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: friday, log: log)

    #expect(events.last == recurred("t1", as: nextID, due: "2026-10-30", id: "id-2", lamport: 5))
  }

  @Test("without the day, it counts as done on the due date")
  func withoutTheDayItCountsAsDoneOnTheDueDate() throws {
    let events = try makeCommands().complete(taskID: TaskID("t1"), log: projectRoutine)

    #expect(events.last == recurred("t1", as: nextID, due: "2026-10-26", id: "id-2", lamport: 5))
  }

  @Test("a repeating task with no due date counts from the day it is done")
  func aRepeatingTaskWithNoDueDateCountsFromTheDayItIsDone() throws {
    let log = [projectCreated("t1", "water plants", lamport: 1), repeatSet("t1", weekly, lamport: 2)]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: friday, log: log)

    #expect(events.last == recurred("t1", as: nextID, due: "2026-10-30", id: "id-2", lamport: 4))
  }

  @Test("a task that does not repeat writes only its completion")
  func aTaskThatDoesNotRepeatWritesOnlyItsCompletion() throws {
    let log = [captured("t1", "pay tax", lamport: 1), dueSet("t1", on: "2026-10-19", lamport: 2)]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    #expect(events == [completed("t1", id: "id-1", on: "2026-10-19", lamport: 3)])
  }

  @Test("a task whose next task exists already writes only its completion")
  func aTaskWhoseNextTaskExistsAlreadyWritesOnlyItsCompletion() throws {
    let log =
      projectRoutine + [
        completed("t1", lamport: 4), recurred("t1", as: nextID, due: "2026-10-26", lamport: 5),
        reopened("t1", lamport: 6),
      ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    #expect(events == [completed("t1", id: "id-1", on: "2026-10-19", lamport: 7)])
  }
}

@Suite("When a repeating project is skipped by command")
struct SkipRepeatingCommandTests {
  @Test("it writes the next task, then drops this one")
  func itWritesTheNextTaskThenDropsThisOne() throws {
    let events = try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: projectRoutine)

    #expect(
      events == [
        recurred("t1", as: nextID, due: "2026-10-26", id: "id-1", lamport: 4),
        dropped("t1", id: "id-2", lamport: 5),
      ])
  }

  @Test("skipping late still lands after today")
  func skippingLateStillLandsAfterToday() throws {
    let events = try makeCommands().skip(taskID: TaskID("t1"), today: date("2026-11-04"), log: projectRoutine)

    #expect(events.first == recurred("t1", as: nextID, due: "2026-11-09", id: "id-1", lamport: 4))
  }

  @Test("a task that does not repeat is refused")
  func aTaskThatDoesNotRepeatIsRefused() {
    #expect(throws: CommandError.notRepeating(TaskID("t1"))) {
      try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: [captured("t1", "pay tax", lamport: 1)])
    }
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().skip(taskID: TaskID("t9"), today: monday, log: projectRoutine)
    }
  }

  @Test("a task whose next task exists already is only dropped")
  func aTaskWhoseNextTaskExistsAlreadyIsOnlyDropped() throws {
    let log =
      projectRoutine + [
        completed("t1", lamport: 4), recurred("t1", as: nextID, due: "2026-10-26", lamport: 5),
        reopened("t1", lamport: 6),
      ]

    let events = try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: log)

    #expect(events == [dropped("t1", id: "id-1", lamport: 7)])
  }
}

@Suite("When a repeating task is given up by command")
struct EndRepeatingCommandTests {
  @Test("dropping it writes only the drop, so the series ends", .scenario("repeating-tasks", "Dropped"))
  func droppingItWritesOnlyTheDrop() throws {
    #expect(try makeCommands().drop(taskID: TaskID("t1"), log: routine) == [dropped("t1", id: "id-1", lamport: 4)])
  }

  @Test("sending it to someday clears the repeat, so the series ends", .scenario("repeating-tasks", "Sent to someday"))
  func sendingItToSomedayClearsTheRepeat() throws {
    let events = try makeCommands().sendToSomeday(taskID: TaskID("t1"), log: routine)

    let state = LibraryState.replay(routine + events)
    #expect(events.suffix(2).map(\.payload) == [prioritized("t1", as: .someday).payload, repeatSet("t1", nil).payload])
    #expect(state.repeatRule(of: TaskID("t1")) == nil)
    #expect(state.scheduledDate(of: TaskID("t1")) == nil)
  }

  @Test("sending a task that does not repeat to someday writes no repeat event")
  func sendingATaskThatDoesNotRepeatToSomedayWritesNoRepeatEvent() throws {
    let events = try makeCommands().sendToSomeday(
      taskID: TaskID("t1"), log: [captured("t1", "pay tax", lamport: 1)])

    #expect(events == [prioritized("t1", as: .someday, id: "id-1", lamport: 2)])
  }
}
