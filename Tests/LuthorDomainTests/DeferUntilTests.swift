import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")

private func state(_ events: [EventEnvelope]) -> LibraryState { LibraryState.replay(events) }

private func plan(_ events: [EventEnvelope], on day: CalendarDate = monday) -> DayPlan {
  state(events).plan(for: .default, on: day, today: monday)
}

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

/// A clarified task, so it is a candidate unless something holds it back.
private let task = [captured("t1", "pay tax", lamport: 1), prioritized("t1", as: .important, lamport: 2)]

@Suite("When a task is held back until a start date")
struct DeferUntilReplayTests {
  @Test("it is no candidate before that day")
  func itIsNoCandidateBeforeThatDay() {
    let candidates = plan(task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)]).candidates

    #expect(candidates.isEmpty)
  }

  @Test("it is a candidate on that day and after it")
  func itIsACandidateOnThatDay() {
    let events = task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)]

    #expect(plan(events, on: date("2026-10-21")).candidates.map(\.task.title) == ["pay tax"])
    #expect(plan(events, on: date("2026-10-22")).candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("clearing the start date makes it a candidate again")
  func clearingTheStartDateMakesItACandidateAgain() {
    let events = task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3), deferUntilSet("t1", on: nil, lamport: 4)]

    #expect(plan(events).candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("a task already planned for the day stays on the plan")
  func aTaskAlreadyPlannedStaysOnThePlan() {
    let events =
      task + [scheduled("t1", on: "2026-10-19", lamport: 3), deferUntilSet("t1", on: "2026-10-21", lamport: 4)]

    #expect(plan(events).entries.map(\.task.title) == ["pay tax"])
  }

  @Test("an ad hoc task waits too")
  func anAdHocTaskWaitsToo() {
    let events = task + [adHocSet("t1", lamport: 3), deferUntilSet("t1", on: "2026-10-21", lamport: 4)]

    #expect(plan(events).candidates.isEmpty)
    #expect(plan(events, on: date("2026-10-21")).candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("the tasks of a project held back wait with it")
  func theTasksOfAProjectHeldBackWaitWithIt() {
    let events = [
      projectCreated("p1", "taxes", lamport: 1), captured("t1", "pay tax", lamport: 2),
      moved("t1", to: "p1", lamport: 3), prioritized("t1", as: .important, lamport: 4),
      deferUntilSet("p1", on: "2026-10-21", lamport: 5),
    ]

    #expect(plan(events).candidates.isEmpty)
    #expect(plan(events, on: date("2026-10-21")).candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("the start date is read back, and is the task's own")
  func theStartDateIsReadBack() {
    let library = state(task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)])

    #expect(library.deferUntil(of: TaskID("t1")) == date("2026-10-21"))
    #expect(library.deferUntil(of: TaskID("nothing")) == nil)
  }

  @Test("a start date for an item that is not there is set aside")
  func aStartDateForAMissingItemIsSetAside() {
    let library = state(task + [deferUntilSet("t9", on: "2026-10-21", lamport: 3)])

    #expect(library.deferUntil(of: TaskID("t9")) == nil)
  }

  @Test("a copy of the task keeps the start date")
  func aCopyKeepsTheStartDate() {
    let library = state(
      task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3), duplicated("t1", as: "t2", lamport: 4)])

    #expect(library.deferUntil(of: TaskID("t2")) == date("2026-10-21"))
  }

  @Test("deleting the task forgets it")
  func deletingTheTaskForgetsIt() {
    let library = state(task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3), taskDeleted("t1", lamport: 4)])

    #expect(library.deferUntil(of: TaskID("t1")) == nil)
  }
}

@Suite("When a start date is set by command")
struct DeferUntilCommandTests {
  @Test("it writes one TaskDeferUntilSet")
  func itWritesOneTaskDeferUntilSet() throws {
    let events = try makeCommands().setDeferUntil(taskID: TaskID("t1"), to: date("2026-10-21"), log: task)

    #expect(events == [deferUntilSet("t1", on: "2026-10-21", id: "id-1", lamport: 3)])
  }

  @Test("setting the start date the task has writes nothing, and nor does clearing none")
  func settingTheSameDateWritesNothing() throws {
    let log = task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)]

    #expect(try makeCommands().setDeferUntil(taskID: TaskID("t1"), to: date("2026-10-21"), log: log) == [])
    #expect(try makeCommands().setDeferUntil(taskID: TaskID("t1"), to: nil, log: task) == [])
  }

  @Test("clearing it writes a TaskDeferUntilSet with no day")
  func clearingItWritesNoDay() throws {
    let log = task + [deferUntilSet("t1", on: "2026-10-21", lamport: 3)]

    let events = try makeCommands().setDeferUntil(taskID: TaskID("t1"), to: nil, log: log)

    #expect(events == [deferUntilSet("t1", on: nil, id: "id-1", lamport: 4)])
  }

  @Test("a task that is not open is refused")
  func aTaskThatIsNotOpenIsRefused() {
    #expect(throws: CommandError.noOpenTask("t9")) {
      try makeCommands().setDeferUntil(taskID: TaskID("t9"), to: date("2026-10-21"), log: task)
    }
  }
}
