import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let weekly = RepeatRule(every: 1, unit: .week)
private let blog = [captured("t1", "write a blog post", lamport: 1)]

private func payloads(_ events: [EventEnvelope]) -> [EventPayload] { events.map(\.payload) }

@Suite("When an occurrence of a series is finished")
struct SeriesCompletionTests {
  @Test(
    "an entry with the day is logged and the task stays open, with no clone",
    .scenario("repeating-tasks", "An entry is logged and the task stays open"))
  func anEntryIsLoggedAndTheTaskStaysOpen() throws {
    let events = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, log: blog)

    let state = LibraryState.replay(blog + events)
    #expect(
      state.entries(of: TaskID("t1")) == [TaskEntry(id: EntryID("id-1"), text: "Done", isDone: true, date: monday)])
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
    #expect(state.context(.default).completedTasks.isEmpty)
    #expect(!events.contains { if case .taskCompleted = $0.payload { true } else { false } })
  }

  @Test("the minutes spent are kept on the entry, and negative ones are refused")
  func theMinutesAreKept() throws {
    let events = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, minutes: 45, log: blog)

    #expect(LibraryState.replay(blog + events).entries(of: TaskID("t1")).map(\.minutes) == [45])
    #expect(throws: CommandError.negativeMinutes) {
      try makeCommands().logDone(taskID: TaskID("t1"), today: monday, minutes: -5, log: blog)
    }
  }

  @Test(
    "with the time of day it is done at, and no block, the entry has that start and no duration",
    .scenario("repeating-tasks", "Done with no block"))
  func aBlocklessOccurrenceHasTheTimeItWasDone() throws {
    let events = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, atMinute: 873, log: blog)

    let entry = try #require(LibraryState.replay(blog + events).entries(of: TaskID("t1")).first)
    #expect(entry.date == monday)
    #expect(entry.start == 873)
    #expect(entry.minutes == 0)
  }

  @Test(
    "with a block that day, the entry has the block's start and length, whatever the time now",
    .scenario("repeating-tasks", "Done with a block"))
  func anOccurrenceInheritsItsBlock() throws {
    let log = blog + [taskBlockSet("b1", task: "t1", 840, 870, on: "2026-10-19", lamport: 3)]

    let events = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, atMinute: 1000, log: log)

    let entry = try #require(LibraryState.replay(log + events).entries(of: TaskID("t1")).first)
    #expect(entry.start == 840)
    #expect(entry.minutes == 30)
  }

  @Test("minutes given for an occurrence with no block are kept next to the time it was done")
  func givenMinutesWithNoBlock() throws {
    let events = try makeCommands().logDone(
      taskID: TaskID("t1"), today: monday, atMinute: 600, minutes: 20, log: blog)

    let entry = try #require(LibraryState.replay(blog + events).entries(of: TaskID("t1")).first)
    #expect(entry.start == 600)
    #expect(entry.minutes == 20)
  }

  @Test("finishing it again adds another entry, in order", .scenario("repeating-tasks", "Finished again"))
  func finishingItAgainAddsAnother() throws {
    let commands = makeCommands()
    let first = try commands.logDone(taskID: TaskID("t1"), today: monday, log: blog)
    let second = try commands.logDone(taskID: TaskID("t1"), today: date("2026-10-21"), log: blog + first)

    let entries = LibraryState.replay(blog + first + second).entries(of: TaskID("t1"))
    #expect(entries.map(\.date) == [monday, date("2026-10-21")])
  }

  @Test("a task with no day to finish it on logs an entry with no day")
  func noDayNoDate() throws {
    let events = try makeCommands().logDone(taskID: TaskID("t1"), log: blog)

    #expect(LibraryState.replay(blog + events).entries(of: TaskID("t1")).map(\.date) == [nil])
  }

  @Test(
    "a task with a rule makes its next entry from the occurrence finished, and leaves its Deadline alone",
    .scenario("repeating-tasks", "The next entry moves on"))
  func aRuleMovesTheNextEntry() throws {
    let log =
      blog + [
        dueSet("t1", on: "2026-10-19", hard: true, minute: 600), repeatSet("t1", weekly),
        entrySet("n0", task: "t1", "-", done: false, on: "2026-10-19"),
      ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.dueDate(of: TaskID("t1")) == DueDate(date: monday, isHard: true, minute: 600))
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone != true }.map(\.date) == [date("2026-10-26")])
  }

  @Test(
    "finishing it late counts the next due date from the day it is done", .scenario("repeating-tasks", "Finished late"))
  func lateCountsFromToday() throws {
    let log =
      blog + [
        dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly),
        entrySet("n0", task: "t1", "-", done: false, on: "2026-10-19"),
      ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: date("2026-11-04"), log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone != true }.map(\.date) == [date("2026-11-09")])
    #expect(state.dueDate(of: TaskID("t1"))?.date == monday)
  }

  @Test(
    "a rule counted from completion makes the next entry a month on, and gives no due date",
    .scenario("repeating-tasks", "Counted from completion"))
  func countedFromCompletion() throws {
    let log = blog + [repeatSet("t1", RepeatRule(every: 1, unit: .month, afterCompletion: true))]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone != true }.map(\.date) == [date("2026-11-19")])
    #expect(state.dueDate(of: TaskID("t1")) == nil)
  }

  @Test(
    "a repeating task planned for today is planned for its next entry, and only its own block today is ticked",
    .scenario("repeating-tasks", "Blocks of the day stay, ticked"), .scenario("repeating-tasks", "Planned for today"))
  func aPlannedTaskKeepsItsBlocksTicked() throws {
    let log =
      blog + [
        dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly),
        taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 6),
        taskBlockSet("b2", task: "t1", 780, 840, on: "2026-10-19", lamport: 7),
        taskBlockSet("b3", task: "t1", 540, 600, on: "2026-10-21", lamport: 8),
      ]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.plannedDays(of: TaskID("t1")) == [monday, date("2026-10-21"), date("2026-10-26")])
    #expect(state.blocks(of: TaskID("t1"), on: monday).map(\.isDone) == [true, false])
    #expect(state.blocks(of: TaskID("t1"), on: date("2026-10-21")).map(\.isDone) == [false])
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone == true }.count == 1)
  }

  @Test(
    "a repeating task planned for a later day is planned for its next entry, counted from that day",
    .scenario("repeating-tasks", "Planned for a later day"))
  func aLaterDayIsReplanned() throws {
    let log =
      blog + [dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly), scheduled("t1", on: "2026-10-23", lamport: 5)]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    #expect(LibraryState.replay(log + events).scheduledDate(of: TaskID("t1")) == date("2026-10-30"))
  }

  @Test(
    "a repeating task planned for an earlier day, left over, is planned for its next entry",
    .scenario("repeating-tasks", "Planned for an earlier day"))
  func aLeftoverIsReplanned() throws {
    let log =
      blog + [dueSet("t1", on: "2026-10-12"), repeatSet("t1", weekly), scheduled("t1", on: "2026-10-12", lamport: 5)]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)

    #expect(LibraryState.replay(log + events).scheduledDate(of: TaskID("t1")) == date("2026-10-26"))
  }

  @Test(
    "a multiple task with no rule is planned for no day when finished",
    .scenario("repeating-tasks", "No recurring date"),
    .scenario("repeating-tasks", "An ad hoc task is not planned by itself"))
  func noRuleIsPlannedForNoDay() throws {
    let log = blog + [scheduled("t1", on: "2026-10-19", lamport: 3)]

    let events = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, log: log)

    #expect(LibraryState.replay(log + events).scheduledDate(of: TaskID("t1")) == nil)
  }

  @Test("a repeating task is a series too")
  func repeatingTasksAreSeries() throws {
    let log = [captured("t1", "write a blog post", lamport: 1), repeatSet("t1", weekly)]

    let events = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: log)
    let state = LibraryState.replay(log + events)

    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone == true }.count == 1)
  }

  @Test("a project that repeats is still completed and followed by a copy")
  func aRepeatingProjectStillCopies() throws {
    let log = [projectCreated("p1", "garden", lamport: 1), repeatSet("p1", weekly, lamport: 2)]

    let events = try makeCommands().complete(taskID: TaskID("p1"), today: monday, log: log)

    #expect(events.contains { if case .taskCompleted = $0.payload { true } else { false } })
    #expect(events.contains { if case .taskRecurred = $0.payload { true } else { false } })
  }

  @Test("a task with no rule is completed, and Log Done logs a time it was done and leaves it open")
  func completeAndLogDone() throws {
    let done = try makeCommands().complete(taskID: TaskID("t1"), today: monday, log: blog)
    let logged = try makeCommands().logDone(taskID: TaskID("t1"), today: monday, log: blog)

    #expect(LibraryState.replay(blog + done).context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
    let state = LibraryState.replay(blog + logged)
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone == true }.count == 1)
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().logDone(taskID: TaskID("t9"), today: monday, log: blog)
    }
  }

  @Test(
    "undo takes the entry, the due date, the ticks and the day back",
    .scenario("undo-redo", "A finished occurrence of a repeating task"))
  func undoTakesItBack() throws {
    let log =
      blog + [
        dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly),
        taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 6),
      ]
    let state = LibraryState.replay(log)
    let commands = makeCommands()
    let events = try commands.complete(taskID: TaskID("t1"), today: monday, log: log)

    let step = try #require(state.undoStep(for: events.map(\.payload)))

    let undone = LibraryState.replay(log + events + commands.append(step.backward, log: log + events))
    #expect(undone.entries(of: TaskID("t1")).isEmpty)
    #expect(undone.dueDate(of: TaskID("t1"))?.date == monday)
    #expect(undone.scheduledDate(of: TaskID("t1")) == monday)
    #expect(undone.blocks(of: TaskID("t1"), on: monday).map(\.isDone) == [false])
  }
}

@Suite("When a series is skipped")
struct SeriesSkipTests {
  @Test(
    "its next entry moves on, the Deadline stays, and no entry is logged",
    .scenario("repeating-tasks", "Skipped, the due date moves on"))
  func theDueDateMovesOn() throws {
    let log = blog + [dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly)]

    let events = try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.dueDate(of: TaskID("t1"))?.date == monday)
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone != true }.map(\.date) == [date("2026-10-26")])
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone == true }.isEmpty)
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test(
    "its blocks on the day go, as it was not done, and it is planned for the next occurrence",
    .scenario("repeating-tasks", "Off the day"))
  func itLeavesItsDay() throws {
    let log =
      blog + [
        dueSet("t1", on: "2026-10-19"), repeatSet("t1", weekly), scheduled("t1", on: "2026-10-19", lamport: 5),
        taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 6),
      ]

    let events = try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-26"))
    #expect(state.blocks(of: TaskID("t1")).isEmpty)
  }

  @Test("a series with no rule has nothing to skip", .scenario("repeating-tasks", "Nothing to skip"))
  func noRuleNothingToSkip() {
    #expect(throws: CommandError.notRepeating(TaskID("t1"))) {
      try makeCommands().skip(taskID: TaskID("t1"), today: monday, log: blog)
    }
  }
}
