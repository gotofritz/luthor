import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When a due date is set by command")
struct DueDateCommandTests {
  static let log = [captured("t1", "pay tax", lamport: 1)]

  @Test("it writes one TaskDueSet")
  func itWritesOneTaskDueSet() throws {
    let events = try makeCommands().setDue(
      taskID: TaskID("t1"), to: date("2026-10-23"), isHard: true, log: Self.log)

    #expect(events == [dueSet("t1", on: "2026-10-23", id: "id-1", lamport: 2)])
  }

  @Test("a target date is written as one")
  func aTargetDateIsWrittenAsOne() throws {
    let events = try makeCommands().setDue(
      taskID: TaskID("t1"), to: date("2026-10-23"), isHard: false, log: Self.log)

    #expect(events == [dueSet("t1", on: "2026-10-23", hard: false, id: "id-1", lamport: 2)])
  }

  @Test("setting the due date the task has writes nothing", .scenario("due-and-start-dates", "Nothing to change"))
  func settingTheDueDateTheTaskHasWritesNothing() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", lamport: 2)]

    let events = try makeCommands().setDue(taskID: TaskID("t1"), to: date("2026-10-23"), isHard: true, log: log)

    #expect(events == [])
  }

  @Test("changing only whether it is hard is a change")
  func changingOnlyWhetherItIsHardIsAChange() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", lamport: 2)]

    let events = try makeCommands().setDue(taskID: TaskID("t1"), to: date("2026-10-23"), isHard: false, log: log)

    #expect(events == [dueSet("t1", on: "2026-10-23", hard: false, id: "id-1", lamport: 3)])
  }

  @Test("clearing it writes a TaskDueSet with no day, and nothing for a task with none")
  func clearingItWritesATaskDueSetWithNoDay() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", lamport: 2)]

    let events = try makeCommands().setDue(taskID: TaskID("t1"), to: nil, isHard: true, log: log)

    #expect(events == [dueSet("t1", on: nil, id: "id-1", lamport: 3)])
    #expect(try makeCommands().setDue(taskID: TaskID("t1"), to: nil, isHard: true, log: Self.log) == [])
  }

  @Test("a time of day is written with the date it is set on, and read back")
  func aTimeOfDayIsWritten() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", lamport: 2)]

    let events = try makeCommands().setDueTime(taskID: TaskID("t1"), to: 570, log: log)

    #expect(events == [dueSet("t1", on: "2026-10-23", minute: 570, id: "id-1", lamport: 3)])
  }

  @Test("setting the time the task has writes nothing, and clearing it writes the date alone")
  func settingTheSameTimeWritesNothing() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", minute: 570, lamport: 2)]

    #expect(try makeCommands().setDueTime(taskID: TaskID("t1"), to: 570, log: log) == [])
    #expect(
      try makeCommands().setDueTime(taskID: TaskID("t1"), to: nil, log: log)
        == [dueSet("t1", on: "2026-10-23", id: "id-1", lamport: 3)])
  }

  @Test("a time needs a due date, and a minute inside the day", .scenario("due-and-start-dates", "A time needs a date"))
  func aTimeNeedsADueDate() {
    #expect(throws: CommandError.noDueDate(TaskID("t1"))) {
      try makeCommands().setDueTime(taskID: TaskID("t1"), to: 570, log: Self.log)
    }
    #expect(throws: CommandError.invalidHours) {
      try makeCommands().setDueTime(
        taskID: TaskID("t1"), to: 24 * 60, log: Self.log + [dueSet("t1", on: "2026-10-23", lamport: 2)])
    }
  }

  @Test(
    "moving the date keeps the time, and the kind of due date the same",
    .scenario("due-and-start-dates", "Moving the date"))
  func movingTheDateKeepsTheTime() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", minute: 570, lamport: 2)]

    let events = try makeCommands().setDue(taskID: TaskID("t1"), to: date("2026-10-30"), isHard: true, log: log)

    #expect(events == [dueSet("t1", on: "2026-10-30", minute: 570, id: "id-1", lamport: 3)])
  }

  @Test("clearing the date clears the time")
  func clearingTheDateClearsTheTime() throws {
    let log = Self.log + [dueSet("t1", on: "2026-10-23", minute: 570, lamport: 2)]

    let events = try makeCommands().setDue(taskID: TaskID("t1"), to: nil, isHard: true, log: log)

    #expect(events == [dueSet("t1", on: nil, id: "id-1", lamport: 3)])
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().setDue(taskID: TaskID("t9"), to: date("2026-10-23"), isHard: true, log: Self.log)
    }
  }
}
