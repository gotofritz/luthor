import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When a task is scheduled by command")
struct ScheduleCommandTests {
  static let log = [captured("t1", "write report", lamport: 1)]

  @Test(
    "it writes one dash entry dated that day, and no TaskScheduled",
    .scenario("day-planning", "Planned"))
  func itWritesOneTaskScheduled() throws {
    let events = try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: Self.log)

    #expect(events.count == 1)
    let entries = LibraryState.replay(Self.log + events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["-"])
    #expect(entries.map(\.isDone) == [false])
    #expect(entries.map(\.date) == [date("2026-10-19")])
  }

  @Test("scheduling it for the day it already has writes nothing", .scenario("day-planning", "Same day"))
  func schedulingForTheSameDayWritesNothing() throws {
    let log = Self.log + [scheduled("t1", on: "2026-10-19", lamport: 2)]

    #expect(try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: log) == [])
  }

  @Test(
    "scheduling it for another day moves it, and its entry with it",
    .scenario("day-planning", "Moved to another day"))
  func schedulingForAnotherDayMovesIt() throws {
    let commands = makeCommands()
    let first = try commands.schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: Self.log)
    let log = Self.log + first

    let events = try commands.schedule(taskID: TaskID("t1"), on: date("2026-10-20"), log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-20")])
    #expect(state.entries(of: TaskID("t1")).count == 1)
  }

  @Test(
    "an unticked entry with no date and no block is given the day instead of a new one",
    .scenario("day-planning", "An entry takes the day"))
  func anEntryThatIsThereIsUsed() throws {
    let log = Self.log + [entrySet("n1", task: "t1", "outline", done: false, lamport: 2)]

    let events = try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: log)

    let entries = LibraryState.replay(log + events).entries(of: TaskID("t1"))
    #expect(entries.map(\.text) == ["outline"])
    #expect(entries.map(\.date) == [date("2026-10-19")])
  }

  @Test(
    "taking it off the day removes the dash made for it and clears the date of any other entry",
    .scenario("day-planning", "Taken off its day"))
  func takingItOffTheDay() throws {
    let commands = makeCommands()
    let dashed = Self.log + (try commands.schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: Self.log))
    let named =
      Self.log + [entrySet("n1", task: "t1", "outline", done: false, lamport: 2)]
    let usedLog = named + (try commands.schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: named))

    let off = try commands.unschedule(taskID: TaskID("t1"), log: dashed)
    let offNamed = try commands.unschedule(taskID: TaskID("t1"), log: usedLog)

    #expect(LibraryState.replay(dashed + off).entries(of: TaskID("t1")).isEmpty)
    let kept = LibraryState.replay(usedLog + offNamed).entries(of: TaskID("t1"))
    #expect(kept.map(\.text) == ["outline"])
    #expect(kept.map(\.date) == [nil])
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().schedule(taskID: TaskID("t9"), on: date("2026-10-19"), log: Self.log)
    }
  }

  @Test(
    "a someday task is promoted to no priority and planned for the day",
    .scenario("day-planning", "A someday task"))
  func aSomedayTaskIsPromotedAndPlanned() throws {
    let log = Self.log + [prioritized("t1", as: .someday, lamport: 2)]

    let events = try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.context(.default).openTasks.first { $0.id == TaskID("t1") }?.priority == nil)
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-19"))
  }

  @Test(
    "a someday task already on the day is promoted too, and nothing else is written",
    .scenario("day-planning", "A someday task"))
  func aSomedayTaskOnTheDayIsPromoted() throws {
    let log = Self.log + [scheduled("t1", on: "2026-10-19", lamport: 2), prioritized("t1", as: .someday, lamport: 3)]

    let events = try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-19"), log: log)

    #expect(events.map(\.payload) == [prioritized("t1", as: nil).payload])
  }

  @Test(
    "a delegated task is reclaimed first, so scheduling it takes it back", .scenario("day-planning", "A delegated task")
  )
  func aDelegatedTaskIsReclaimedFirst() throws {
    let log = Self.log + [delegated("t1", to: "Sam", lamport: 2)]

    let events = try makeCommands().schedule(taskID: TaskID("t1"), on: date("2026-10-20"), log: log)

    #expect(events.first == reclaimed("t1", id: "id-1", lamport: 3))
    let state = LibraryState.replay(log + events)
    #expect(state.delegation(of: TaskID("t1")) == nil)
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
  }

  @Test("unscheduling takes the dash that carried the day away, and writes nothing for a task with no day")
  func unschedulingTakesTheDashAway() throws {
    let log = Self.log + [scheduled("t1", on: "2026-10-19", lamport: 2)]

    let events = try makeCommands().unschedule(taskID: TaskID("t1"), log: log)

    #expect(events.count == 1)
    #expect(LibraryState.replay(log + events).scheduledDate(of: TaskID("t1")) == nil)
    #expect(try makeCommands().unschedule(taskID: TaskID("t1"), log: Self.log) == [])
  }

  @Test("unscheduling a task that is not open is refused")
  func unschedulingATaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().unschedule(taskID: TaskID("t9"), log: Self.log)
    }
  }
}

@Suite("When the order of a day's plan is set by command")
struct OrderPlanCommandTests {
  static let log = [captured("t1", "write report", lamport: 1), captured("t2", "call bank", lamport: 2)]

  @Test("it writes one DayPlanOrdered")
  func itWritesOneDayPlanOrdered() throws {
    let events = try makeCommands().orderPlan(
      of: .default, on: date("2026-10-19"), as: [TaskID("t2"), TaskID("t1")], log: Self.log)

    #expect(events == [planOrdered(["t2", "t1"], on: "2026-10-19", id: "id-1", lamport: 3)])
  }

  @Test("the order it already has writes nothing")
  func theOrderItAlreadyHasWritesNothing() throws {
    let log = Self.log + [planOrdered(["t2", "t1"], on: "2026-10-19", lamport: 3)]

    let events = try makeCommands().orderPlan(
      of: .default, on: date("2026-10-19"), as: [TaskID("t2"), TaskID("t1")], log: log)

    #expect(events == [])
  }

  @Test("an empty order for a day that has none writes nothing, and one that has is cleared")
  func anEmptyOrderIsNoOrder() throws {
    let none = try makeCommands().orderPlan(of: .default, on: date("2026-10-19"), as: [], log: Self.log)
    let log = Self.log + [planOrdered(["t2", "t1"], on: "2026-10-19", lamport: 3)]
    let cleared = try makeCommands().orderPlan(of: .default, on: date("2026-10-19"), as: [], log: log)

    #expect(none == [])
    #expect(cleared.count == 1)
    #expect(LibraryState.replay(log + cleared).manualOrder(in: .default, on: date("2026-10-19")) == nil)
  }

  @Test("a task that is not open in the context is refused")
  func aTaskThatIsNotOpenInTheContextIsRefused() {
    let log = Self.log + [contextCreated("work", "Work", lamport: 3)]

    #expect(throws: CommandError.noOpenTask("t1")) {
      try makeCommands().orderPlan(of: ContextID("work"), on: date("2026-10-19"), as: [TaskID("t1")], log: log)
    }
  }

  @Test("a context that does not exist is refused")
  func aContextThatDoesNotExistIsRefused() {
    #expect(throws: CommandError.noContext(ContextID("gone"))) {
      try makeCommands().orderPlan(of: ContextID("gone"), on: date("2026-10-19"), as: [], log: Self.log)
    }
  }
}

@Suite("When a task is delegated by command")
struct DelegateCommandTests {
  static let log = [captured("t1", "get quote", lamport: 1)]

  @Test("delegating takes the task off its day: the dash that carried it goes", .scenario("day-planning", "Delegated"))
  func delegatingTakesTheTaskOffItsDay() throws {
    let planned = Self.log + [scheduled("t1", on: "2026-10-19", lamport: 2)]

    let events = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: nil, log: planned)

    #expect(LibraryState.replay(planned + events).scheduledDate(of: TaskID("t1")) == nil)
    #expect(entries(planned + events) == ["waiting for Sam|true|2026-10-19|-"])
  }

  /// The entries of `t1` after `events` follow `log`, as text, tick and day.
  private func entries(_ log: [EventEnvelope]) -> [String] {
    LibraryState.replay(log).entries(of: TaskID("t1")).map {
      "\($0.text)|\($0.isDone.map(String.init) ?? "-")|\($0.date?.isoString ?? "-")|\($0.minutes.map(String.init) ?? "-")"
    }
  }

  @Test(
    "it writes a TaskDelegated with who, since when and the follow-up date and adds a ticked entry",
    .scenario("day-planning", "Delegated"),
    .scenario("day-planning", "Delegating a task with no entries"))
  func itWritesATaskDelegatedAndAnEntry() throws {
    let events = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "  Sam ", since: date("2026-10-19"), followUp: date("2026-10-21"), log: Self.log)

    #expect(events.first == delegated("t1", to: "Sam", followUp: "2026-10-21", id: "id-1", lamport: 2))
    let state = LibraryState.replay(Self.log + events)
    #expect(entries(Self.log + events) == ["waiting for Sam|true|2026-10-19|-"])
    #expect(state.delegation(of: TaskID("t1"))?.person == "Sam")
  }

  @Test(
    "the notes the task has are left as they were, and none is written",
    .scenario("day-planning", "Delegating a task with no entries"))
  func theNotesAreLeftAsTheyWere() throws {
    let log = Self.log + [noted("t1", "ask for two quotes", lamport: 3)]

    let events = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: nil, log: log)

    #expect(LibraryState.replay(log + events).context(.default).openTasks.first?.notes == "ask for two quotes")
  }

  @Test(
    "a task that is multiple already gets only the entry",
    .scenario("day-planning", "Delegated with entries"))
  func aMultipleTaskGetsOnlyTheEntry() throws {
    let log = Self.log + [modeSet("t1", .multiple, lamport: 3)]

    let events = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: nil, log: log)

    #expect(events.count == 2)
    #expect(entries(log + events) == ["waiting for Sam|true|2026-10-19|-"])
  }

  @Test(
    "waiting for someone else adds an entry again, and the same person with a new follow-up none",
    .scenario("day-planning", "Delegated with entries"))
  func waitingForSomeoneElseAddsAnEntryAgain() throws {
    let log =
      Self.log + [delegated("t1", to: "Sam", since: "2026-10-19", lamport: 3), modeSet("t1", .multiple, lamport: 4)]

    let another = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Kim", since: date("2026-10-20"), followUp: nil, log: log)
    let followUp = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: date("2026-10-26"), log: log)

    #expect(entries(log + another) == ["waiting for Kim|true|2026-10-20|-"])
    #expect(
      followUp == [delegated("t1", to: "Sam", since: "2026-10-19", followUp: "2026-10-26", id: "id-1", lamport: 5)])
  }

  @Test("delegating again to the same person on the same terms writes nothing")
  func delegatingAgainOnTheSameTermsWritesNothing() throws {
    let log = Self.log + [delegated("t1", to: "Sam", followUp: "2026-10-21", lamport: 3)]

    let events = try makeCommands().delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: date("2026-10-21"), log: log)

    #expect(events == [])
  }

  @Test("a blank name is refused")
  func aBlankNameIsRefused() {
    #expect(throws: CommandError.blankTitle) {
      try makeCommands().delegate(
        taskID: TaskID("t1"), to: "   ", since: date("2026-10-19"), followUp: nil, log: Self.log)
    }
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().delegate(
        taskID: TaskID("t9"), to: "Sam", since: date("2026-10-19"), followUp: nil, log: Self.log)
    }
  }

  @Test(
    "reclaiming writes a TaskReclaimed and a ticked entry, and nothing for a task that is not delegated",
    .scenario("day-planning", "Reclaimed with entries"),
    .scenario("day-planning", "Reclaiming a task with no entries"))
  func reclaimingWritesATaskReclaimedAndAnEntry() throws {
    let log = Self.log + [delegated("t1", to: "Sam", lamport: 3)]
    let today = date("2026-10-22")

    let events = try makeCommands().reclaim(taskID: TaskID("t1"), on: today, log: log)

    #expect(events.first == reclaimed("t1", id: "id-1", lamport: 4))
    #expect(entries(log + events) == ["stopped waiting for Sam|true|2026-10-22|-"])
    #expect(try makeCommands().reclaim(taskID: TaskID("t1"), on: today, log: Self.log) == [])
  }

  @Test(
    "a wait and its end are two entries, in order, and the notes stay empty",
    .scenario("day-planning", "Delegated with entries"))
  func aWaitAndItsEndAreTwoEntries() throws {
    let commands = makeCommands()
    let first = try commands.delegate(
      taskID: TaskID("t1"), to: "Sam", since: date("2026-10-19"), followUp: nil, log: Self.log)
    var log = Self.log + first
    log += try commands.reclaim(taskID: TaskID("t1"), on: date("2026-10-22"), log: log)

    #expect(
      entries(log) == ["waiting for Sam|true|2026-10-19|-", "stopped waiting for Sam|true|2026-10-22|-"])
    let open = LibraryState.replay(log).context(.default).openTasks
    #expect(open.count == 1)
    #expect(open.first?.notes == nil)
  }

  @Test("reclaiming a task that is not open is refused")
  func reclaimingATaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().reclaim(taskID: TaskID("t9"), on: date("2026-10-22"), log: Self.log)
    }
  }
}

@Suite("When a task is dropped or sent to someday by command")
struct DecideCommandTests {
  static let log = [captured("t1", "old idea", lamport: 1), scheduled("t1", on: "2026-10-19", lamport: 2)]

  @Test("dropping writes one TaskDropped")
  func droppingWritesOneTaskDropped() throws {
    #expect(try makeCommands().drop(taskID: TaskID("t1"), log: Self.log) == [dropped("t1", id: "id-1", lamport: 3)])
  }

  @Test("dropping a task that is not open is refused")
  func droppingATaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().drop(taskID: TaskID("t9"), log: Self.log)
    }
  }

  @Test(
    "sending to someday takes the task off its day and gives it the someday priority",
    .scenario("day-planning", "Someday"))
  func sendingToSomedayTakesTheTaskOffItsDay() throws {
    let events = try makeCommands().sendToSomeday(taskID: TaskID("t1"), log: Self.log)

    #expect(
      events == [unscheduled("t1", id: "id-1", lamport: 3), prioritized("t1", as: .someday, id: "id-2", lamport: 4)])
  }

  @Test("sending an unscheduled task to someday only gives it the priority")
  func sendingAnUnscheduledTaskToSomedayOnlyGivesItThePriority() throws {
    let log = [captured("t1", "old idea", lamport: 1)]

    let events = try makeCommands().sendToSomeday(taskID: TaskID("t1"), log: log)

    #expect(events == [prioritized("t1", as: .someday, id: "id-1", lamport: 2)])
  }

  @Test("sending a task that is not open to someday is refused")
  func sendingATaskThatIsNotOpenToSomedayIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().sendToSomeday(taskID: TaskID("t9"), log: Self.log)
    }
  }
}
