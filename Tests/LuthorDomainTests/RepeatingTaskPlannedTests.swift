import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let monday = date("2026-10-19")
private let weekly = RepeatRule(every: 1, unit: .week)
private let blog = [captured("t1", "write a blog post", lamport: 1), modeSet("t1", .multiple, lamport: 2)]

@Suite("When a task repeats")
struct RepeatingTaskPlannedTests {
  @Test(
    "setting a repeat on a multiple task with a due date plans it for the date of its next entry",
    .scenario("repeating-tasks", "A repeating task is planned for its next entry"))
  func aRepeatPlansTheTask() throws {
    let log = blog + [dueSet("t1", on: "2026-10-22")]

    let events = try makeCommands().setRepeat(taskID: TaskID("t1"), to: weekly, dueIfNone: nil, log: log)

    #expect(LibraryState.replay(log + events).scheduledDate(of: TaskID("t1")) == date("2026-10-22"))
  }

  @Test(
    "taking the planned date off takes the recurring date off, and the rule stays",
    .scenario("repeating-tasks", "Unplanning takes the recurring date off"))
  func unplanningTakesTheRecurringDateOff() throws {
    let log = blog + [dueSet("t1", on: "2026-10-22"), repeatSet("t1", weekly)]
    let commands = makeCommands()
    let planned = try commands.setRepeat(taskID: TaskID("t1"), to: weekly, dueIfNone: nil, log: log)

    let events = try commands.unschedule(taskID: TaskID("t1"), log: log + planned)

    let state = LibraryState.replay(log + planned + events)
    #expect(state.scheduledDate(of: TaskID("t1")) == nil)
    #expect(state.dueDate(of: TaskID("t1")) == nil)
    #expect(state.repeatRule(of: TaskID("t1")) == weekly)
    #expect(state.entries(of: TaskID("t1")).filter { $0.isDone != true }.map(\.date) == [nil])
  }

  @Test("finishing an occurrence after that makes one entry for the next, not two")
  func finishingAfterUnplanningKeepsOneNextEntry() throws {
    let log = blog + [dueSet("t1", on: "2026-10-22"), repeatSet("t1", weekly)]
    let commands = makeCommands()
    let planned = try commands.setRepeat(taskID: TaskID("t1"), to: weekly, dueIfNone: nil, log: log)
    let unplanned = try commands.unschedule(taskID: TaskID("t1"), log: log + planned)
    let before = log + planned + unplanned

    let events = try commands.complete(taskID: TaskID("t1"), today: monday, log: before)

    let entries = LibraryState.replay(before + events).entries(of: TaskID("t1"))
    #expect(entries.filter { $0.isDone != true }.count == 1)
  }

  @Test("a task with no rule is taken off its day and nothing else changes")
  func noRuleOnlyUnplans() throws {
    let log = blog + [dueSet("t1", on: "2026-10-22"), scheduled("t1", on: "2026-10-22", lamport: 5)]

    let events = try makeCommands().unschedule(taskID: TaskID("t1"), log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.scheduledDate(of: TaskID("t1")) == nil)
    #expect(state.dueDate(of: TaskID("t1"))?.date == date("2026-10-22"))
  }
}

@Suite("When a standalone task is converted to multiple")
struct ConvertingToMultipleTests {
  @Test(
    "a done task starts its History with an entry ticked on the day it was done",
    .scenario("repeating-tasks", "A done standalone task becomes the first entry"))
  func aDoneTaskBecomesTheFirstEntry() throws {
    let log = [captured("t1", "write a blog post", lamport: 1), completed("t1", on: "2026-10-19")]

    let events = try makeCommands().setMode(taskID: TaskID("t1"), to: .multiple, log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.mode(of: TaskID("t1")) == .multiple)
    #expect(state.entries(of: TaskID("t1")).map(\.isDone) == [true])
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [monday])
  }

  @Test(
    "an open task adds no entry", .scenario("repeating-tasks", "An open standalone task adds no entry"))
  func anOpenTaskAddsNone() throws {
    let log = [captured("t1", "write a blog post", lamport: 1)]

    let events = try makeCommands().setMode(taskID: TaskID("t1"), to: .multiple, log: log)

    #expect(LibraryState.replay(log + events).entries(of: TaskID("t1")).isEmpty)
  }
}
