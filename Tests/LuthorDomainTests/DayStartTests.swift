import Foundation
import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When the day start is worked out")
struct DayStartTests {
  private func dayStart(_ events: [EventEnvelope], context: String = "default") -> Int {
    LibraryState.replay(events).plan(for: ContextID(context), on: monday, today: monday).dayStart
  }

  @Test("a day starts at nine unless told otherwise", .scenario("day-planning", "Nine"))
  func aDayStartsAtNine() {
    #expect(dayStart([]) == 540)
    #expect(LibraryState.replay([]).globalSettings.dayStart == 540)
  }

  @Test("the global setting moves it, on every weekday")
  func theGlobalSettingMovesIt() {
    let events = [settingChanged(.dayStart, to: "480", lamport: 1)]

    #expect(dayStart(events) == 480)
    let tuesday = LibraryState.replay(events).plan(for: .default, on: date("2026-10-20"), today: monday)
    #expect(tuesday.dayStart == 480)
  }

  @Test("a value that is not a time of the day falls back to nine", arguments: ["-5", "1800", "abc", ""])
  func aValueThatIsNotATimeFallsBack(value: String) {
    #expect(dayStart([settingChanged(.dayStart, to: value, lamport: 1)]) == 540)
  }

  @Test("clearing the setting goes back to nine")
  func clearingTheSettingGoesBackToNine() {
    let events = [settingChanged(.dayStart, to: "480", lamport: 1), settingChanged(.dayStart, to: nil, lamport: 2)]

    #expect(dayStart(events) == 540)
  }

  @Test("the events and settings of the removed day hours and capacity still replay, and change nothing")
  func theRemovedEventsStillReplayAndChangeNothing() {
    let events = [
      captured("t1", "write report", lamport: 1), scheduled("t1", on: "2026-10-19", lamport: 2),
      dayHoursSet(600, 1080, on: "2026-10-19", lamport: 3), dayCapacitySet(60, on: "2026-10-19", lamport: 4),
      removedSetting("dayStartMonday", "480", lamport: 5), removedSetting("dayEndMonday", "960", lamport: 6),
      removedSetting("capacityMonday", "60", lamport: 7), removedSetting("bufferPercentage", "10", lamport: 8),
    ]

    let plan = LibraryState.replay(events).plan(for: .default, on: monday, today: monday)

    #expect(plan.dayStart == 540)
    #expect(plan.slots().map(\.start) == [540])
  }

  @Test(
    "the day changes at 04:00 unless the setting says otherwise", .scenario("day-planning", "The day changes at four"))
  func theDayChangesAtFourByDefault() {
    #expect(LibraryState.replay([]).globalSettings.dayChangesAt == 240)
    #expect(LibraryState.replay([]).globalSettings.dayLimit == 24 * 60 + 240)
    let changed = [settingChanged(.dayChangesAt, to: "180", lamport: 1)]
    #expect(LibraryState.replay(changed).globalSettings.dayChangesAt == 180)
    let tooLate = [settingChanged(.dayChangesAt, to: "900", lamport: 1)]
    #expect(LibraryState.replay(tooLate).globalSettings.dayChangesAt == 240)
  }

  /// A `SettingChanged` for a key this build no longer has, as an older build wrote it.
  private func removedSetting(_ key: String, _ value: String, lamport: UInt64) -> EventEnvelope {
    let json = Data(#"{"key":"\#(key)","value":"\#(value)"}"#.utf8)
    guard let changed = try? JSONDecoder().decode(SettingChanged.self, from: json) else {
      preconditionFailure("a setting written by an older build must decode")
    }
    return EventEnvelope(
      id: EventID("setting-\(key)"), deviceID: DeviceID("mac"), lamport: lamport, payload: .settingChanged(changed))
  }
}

@Suite("When a day's plan is laid out on its hours")
struct PlanSlotTests {
  private let events = [
    captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
    estimated("t1", as: 60, lamport: 3), scheduled("t1", on: "2026-10-19", lamport: 4),
    captured("t2", "call bank", lamport: 5), prioritized("t2", as: .important, lamport: 6),
    estimated("t2", as: 30, lamport: 7), scheduled("t2", on: "2026-10-19", lamport: 8),
  ]

  @Test("tasks follow one another from the start of the day, as long as their minutes")
  func tasksFollowOneAnotherFromTheStartOfTheDay() {
    let plan = LibraryState.replay(events).plan(for: .default, on: monday, today: monday)

    #expect(plan.slots().map(\.entry.task.title) == ["write report", "call bank"])
    #expect(plan.slots().map(\.start) == [540, 600])
    #expect(plan.slots().map(\.end) == [600, 630])
  }

  @Test("the day start setting moves them", .scenario("day-planning", "The setting moves it"))
  func theDayStartSettingMovesThem() {
    let plan = LibraryState.replay(events + [settingChanged(.dayStart, to: "480", lamport: 9)])
      .plan(for: .default, on: monday, today: monday)

    #expect(plan.dayStart == 480)
    #expect(plan.slots().map(\.start) == [480, 540])
  }

  @Test("an empty plan has no slots")
  func anEmptyPlanHasNoSlots() {
    #expect(LibraryState.replay([]).plan(for: .default, on: monday, today: monday).slots().isEmpty)
  }
}

@Suite("When a planned task is given a start of its own")
struct TaskStartTests {
  private let events = [
    captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
    estimated("t1", as: 60, lamport: 3), scheduled("t1", on: "2026-10-19", lamport: 4),
    captured("t2", "call bank", lamport: 5), prioritized("t2", as: .important, lamport: 6),
    estimated("t2", as: 30, lamport: 7), scheduled("t2", on: "2026-10-19", lamport: 8),
  ]

  private func plan(_ more: [EventEnvelope] = []) -> DayPlan {
    LibraryState.replay(events + more).plan(for: .default, on: monday, today: monday)
  }

  @Test("it stands where it was told to, and the others follow from the start of the day")
  func itStandsWhereItWasToldTo() {
    let slots = plan([startSet("t1", 780, on: "2026-10-19", lamport: 9)]).slots()

    #expect(slots.map(\.entry.task.title) == ["call bank", "write report"])
    #expect(slots.map(\.start) == [540, 780])
  }

  @Test("the tasks that follow do not start before the time given, such as now")
  func theTasksThatFollowDoNotStartBeforeNow() {
    #expect(plan().slots(notBefore: 600).map(\.start) == [600, 660])
    #expect(plan().slots(notBefore: 300).map(\.start) == [540, 600])
  }

  @Test(
    "the tasks that follow go round a task with a start of its own",
    .scenario("day-planning", "A task with a start of its own"))
  func theTasksThatFollowGoRoundIt() {
    let slots = plan([startSet("t2", 570, on: "2026-10-19", lamport: 9)]).slots()

    #expect(slots.map(\.entry.task.title) == ["call bank", "write report"])
    #expect(slots.map(\.start) == [570, 600])
  }

  @Test("clearing it lets the task follow the others again")
  func clearingItLetsTheTaskFollowAgain() {
    let cleared = [
      startSet("t1", 780, on: "2026-10-19", lamport: 9), startSet("t1", nil, on: "2026-10-19", lamport: 10),
    ]

    #expect(plan(cleared).slots().map(\.start) == [540, 600])
  }

  @Test("it is lost when the task is planned for another day, or taken off the plan")
  func itIsLostWhenThePlanChanges() {
    let started = [startSet("t1", 780, on: "2026-10-19", lamport: 9)]

    let toTuesday = scheduled("t1", on: "2026-10-20", lamport: 10)
    let toMonday = scheduled("t1", on: "2026-10-19", lamport: 11)
    let moved = LibraryState.replay(events + started + [toTuesday])
    let back = LibraryState.replay(events + started + [toTuesday, toMonday])
    let off = LibraryState.replay(events + started + [unscheduled("t1", lamport: 10), toMonday])

    #expect(moved.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == nil)
    #expect(back.startMinute(of: TaskID("t1"), on: monday) == nil)
    #expect(off.startMinute(of: TaskID("t1"), on: monday) == nil)
  }

  @Test("a start for a task that is not planned that day is ignored")
  func aStartForATaskNotPlannedThatDayIsIgnored() {
    let state = LibraryState.replay(events + [startSet("t1", 780, on: "2026-10-20", lamport: 9)])

    #expect(state.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == nil)
    #expect(state.startMinute(of: TaskID("t1"), on: monday) == nil)
  }
}

@Suite("When a task's start is set by command")
struct TaskStartCommandTests {
  private let log = [captured("t1", "write report", lamport: 1)]

  @Test("it plans the task for the day, then gives it a block as long as its estimate from the start")
  func itPlansTheTaskThenGivesItABlock() throws {
    let estimated = log + [estimated("t1", as: 45, lamport: 2)]
    let events = try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: 600, log: estimated)

    #expect(events.count == 3)
    guard case .entrySet(let planning)? = events.first?.payload else {
      Issue.record("no entry carries the day")
      return
    }
    #expect(planning.date == monday)
    guard case .blockSet(let block)? = events.last?.payload else {
      Issue.record("no block was set")
      return
    }
    #expect(block.taskID == TaskID("t1"))
    #expect(block.date == monday)
    #expect(block.start == 600)
    #expect(block.end == 645)
  }

  @Test("on a task already started that day it moves the block, and writes nothing for the same start")
  func onAStartedTaskItMovesTheBlock() throws {
    let planned =
      log + [scheduled("t1", on: "2026-10-19", lamport: 2), taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19")]

    let events = try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: 600, log: planned)
    let again = try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: 540, log: planned)

    #expect(events.map(\.payload) == [taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-19").payload])
    #expect(again.isEmpty)
  }

  @Test("on a task with a start set before blocks it clears that start and gives it a block")
  func aStartSetBeforeBlocksBecomesABlock() throws {
    let planned =
      log + [scheduled("t1", on: "2026-10-19", lamport: 2), startSet("t1", 540, on: "2026-10-19", lamport: 3)]

    let events = try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: 600, log: planned)

    let state = LibraryState.replay(planned + events)
    #expect(state.startMinute(of: TaskID("t1"), on: monday) == 600)
    #expect(state.blocks(of: TaskID("t1"), on: monday).count == 1)
    #expect(events.map(\.payload).contains(startSet("t1", nil, on: "2026-10-19").payload))
  }

  @Test("clearing the start takes the task's blocks off the day")
  func clearingTheStartTakesTheBlocksOff() throws {
    let planned =
      log + [scheduled("t1", on: "2026-10-19", lamport: 2), taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19")]

    let events = try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: nil, log: planned)

    #expect(events.map(\.payload) == [blockDeleted("b1").payload])
  }

  @Test("clearing the start of a task that is not planned that day writes nothing")
  func clearingTheStartOfAnUnplannedTaskWritesNothing() throws {
    #expect(try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: nil, log: log).isEmpty)
  }

  @Test("a minute outside the day is refused", arguments: [-1, 1800])
  func aMinuteOutsideTheDayIsRefused(minute: Int) {
    #expect(throws: CommandError.invalidHours) {
      try makeCommands().setStart(taskID: TaskID("t1"), on: monday, minute: minute, log: log)
    }
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("gone")) {
      try makeCommands().setStart(taskID: TaskID("gone"), on: monday, minute: 600, log: log)
    }
  }
}
