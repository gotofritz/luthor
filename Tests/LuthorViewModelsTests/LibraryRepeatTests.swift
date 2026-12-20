import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")
private let weekly = RepeatRule(every: 1, unit: .week)

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = []) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { monday },
    now: { 873 })
  library.reload()
  return (library, log)
}

/// A weekly task due today.
private let routine = [
  captured("t1", "water plants", lamport: 1),
  dueSet("t1", on: "2026-10-19", lamport: 2),
  repeatSet("t1", weekly, lamport: 3),
  entrySet("n0", task: "t1", "-", done: false, on: "2026-10-19", lamport: 3),
]

@MainActor
@Suite("When a repeating task is completed in the window")
struct CompleteRepeatingViewModelTests {
  @Test("an entry is logged for today and the due date moves a week on, in the same task")
  func theOccurrenceIsLoggedAndTheDueDateMoves() {
    let (library, log) = makeLibrary(routine)

    library.complete(TaskID("t1"))

    #expect(library.entries(of: TaskID("t1")).map(\.isDone) == [true, false])
    #expect(library.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-19"), date("2026-10-26")])
    #expect(library.dueDate(of: TaskID("t1"))?.date == date("2026-10-26"))
    _ = log
    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-26"), isHard: true))
    #expect(library.repeatRule(of: TaskID("t1")) == weekly)
  }

  @Test("a task that does not repeat writes only its completion")
  func aTaskThatDoesNotRepeatWritesOnlyItsCompletion() {
    let (library, log) = makeLibrary([captured("t1", "pay tax", lamport: 1)])

    library.complete(TaskID("t1"))

    #expect(
      log.events == [captured("t1", "pay tax", lamport: 1), completed("t1", id: "id-1", on: "2026-10-19", lamport: 2)])
  }
}

@MainActor
@Suite("When a repeat is set or ended in the window")
struct SetRepeatViewModelTests {
  @Test("a task with no due date stays without one, and repeats after it is done")
  func aTaskWithNoDueDateStaysWithoutOne() {
    let (library, log) = makeLibrary([captured("t1", "water plants", lamport: 1)])
    library.showDay(date("2026-10-21"))

    library.setRepeat(TaskID("t1"), to: weekly)

    let afterDone = RepeatRule(every: 1, unit: .week, afterCompletion: true)
    #expect(log.events.suffix(1) == [repeatSet("t1", afterDone, id: "id-1", lamport: 2)])
    #expect(library.dueDate(of: TaskID("t1")) == nil)
    #expect(library.repeatRule(of: TaskID("t1")) == afterDone)
  }

  @Test("stopping the repeat clears the rule and keeps the due date", .scenario("repeating-tasks", "Stop Repeating"))
  func stoppingTheRepeatClearsTheRule() {
    let (library, log) = makeLibrary(routine)

    library.stopRepeating(TaskID("t1"))

    #expect(log.events.last == repeatSet("t1", nil, id: "id-1", lamport: 4))
    #expect(library.repeatRule(of: TaskID("t1")) == nil)
    #expect(library.dueDate(of: TaskID("t1")) != nil)
  }

  @Test("skipping moves the due date on, with no entry, and leaves the task")
  func skippingMovesTheDueDateOn() {
    let (library, log) = makeLibrary(routine)

    library.skip(TaskID("t1"))

    #expect(library.dueDate(of: TaskID("t1"))?.date == date("2026-10-26"))
    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-26")])
    #expect(library.entries(of: TaskID("t1")).map(\.isDone) == [false])
    _ = log
  }

  @Test("giving a task up ends the series: dropping writes no next task, and someday clears the rule")
  func givingATaskUpEndsTheSeries() {
    let (dropping, droppingLog) = makeLibrary(routine)
    dropping.dropTask(TaskID("t1"))
    let (someday, somedayLog) = makeLibrary(routine)
    someday.sendToSomeday(TaskID("t1"))

    #expect(droppingLog.events.suffix(1) == [dropped("t1", id: "id-1", lamport: 4)])
    #expect(somedayLog.events.suffix(1) == [repeatSet("t1", nil, id: "id-2", lamport: 5)])
    #expect(someday.repeatRule(of: TaskID("t1")) == nil)
  }
}

@MainActor
@Suite("When the repeat is edited on a card")
struct RepeatCardViewModelTests {
  private func draft(_ rule: RepeatRule?, due: DueDate?) -> TaskCardDraft {
    TaskCardDraft(
      title: "water plants", priority: nil, estimate: nil, due: due, notes: "", repeatRule: rule)
  }

  @Test("OK keeps a repeat with its due date, and writes nothing when it is unchanged")
  func okKeepsARepeat() {
    let (library, log) = makeLibrary([captured("t1", "water plants", lamport: 1)])
    let due = DueDate(date: date("2026-10-23"), isHard: false)

    library.editCard(.task(TaskID("t1")))
    library.saveCard(ofTask: TaskID("t1"), draft(weekly, due: due))
    let written = log.events.count
    library.editCard(.task(TaskID("t1")))
    library.saveCard(ofTask: TaskID("t1"), draft(weekly, due: due))

    #expect(library.repeatRule(of: TaskID("t1")) == weekly)
    #expect(library.dueDate(of: TaskID("t1")) == due)
    #expect(log.events.count == written)
  }

  @Test("a repeat with no due date leaves it without one, and repeats after it is done")
  func aRepeatWithNoDueDateLeavesItWithoutOne() {
    let (library, _) = makeLibrary([captured("t1", "water plants", lamport: 1)])

    library.editCard(.task(TaskID("t1")))
    library.saveCard(ofTask: TaskID("t1"), draft(weekly, due: nil))

    #expect(library.dueDate(of: TaskID("t1")) == nil)
    #expect(library.repeatRule(of: TaskID("t1")) == RepeatRule(every: 1, unit: .week, afterCompletion: true))
  }

  @Test("OK with no repeat on a card that had one stops it")
  func okWithNoRepeatStopsIt() {
    let (library, _) = makeLibrary(routine)

    library.editCard(.task(TaskID("t1")))
    library.saveCard(ofTask: TaskID("t1"), draft(nil, due: DueDate(date: monday, isHard: true)))

    #expect(library.repeatRule(of: TaskID("t1")) == nil)
  }
}

@Suite("When a repeat is described")
struct RepeatSummaryTests {
  @Test(
    "the card says how often",
    arguments: [
      (RepeatRule(every: 1, unit: .day), "Repeats every day"),
      (RepeatRule(every: 3, unit: .day), "Repeats every 3 days"),
      (RepeatRule(every: 1, unit: .week), "Repeats every week"),
      (RepeatRule(every: 1, unit: .week, weekdays: [.thursday, .monday]), "Repeats every week on Mon, Thu"),
      (RepeatRule(every: 2, unit: .week, weekdays: [.monday]), "Repeats every 2 weeks on Mon"),
      (RepeatRule(every: 1, unit: .month), "Repeats every month"),
      (RepeatRule(every: 2, unit: .year), "Repeats every 2 years"),
      (RepeatRule(every: 1, unit: .week, afterCompletion: true), "Repeats 1 week after it is done"),
      (RepeatRule(every: 3, unit: .day, afterCompletion: true), "Repeats 3 days after it is done"),
    ])
  func theCardSaysHowOften(rule: RepeatRule, summary: String) {
    #expect(rule.summary == summary)
  }
}

@MainActor
@Suite("When the due date of a repeating task is cleared on its card")
struct ClearDueOfRepeatingTaskTests {
  @Test(
    "the repeat stays, and from then on counts from the day the task is done",
    .scenario("repeating-tasks", "Clearing the due date"))
  func repeatStaysAndCountsFromCompletion() {
    let (library, _) = makeLibrary(routine)

    library.clearDue(TaskID("t1"))

    #expect(library.dueDate(of: TaskID("t1")) == nil)
    #expect(library.repeatRule(of: TaskID("t1")) == RepeatRule(every: 1, unit: .week, afterCompletion: true))
  }

  @Test("a task that does not repeat just loses its due date")
  func plainTaskLosesItsDueDate() {
    let (library, _) = makeLibrary([captured("t1", "pay tax", lamport: 1)])
    library.setDue(TaskID("t1"), to: date("2026-11-01"), isHard: true)

    library.clearDue(TaskID("t1"))

    #expect(library.dueDate(of: TaskID("t1")) == nil)
  }
}

@MainActor
@Suite("When a repeating task is done in the priorities")
struct DoneOccurrenceInPrioritiesTests {
  private let important = routine + [prioritized("t1", as: .important, lamport: 4)]

  @Test("the series stays in the list when an occurrence is done, as one row")
  func theSeriesStaysAsOneRow() {
    let (library, _) = makeLibrary(important)
    library.show(.priorities)
    library.togglePriority(.important)

    library.complete(TaskID("t1"))

    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.completedTaskIDs.isEmpty)
  }

  @Test("it is still one row once completed tasks are shown")
  func itIsStillOneRowWhenCompletedAreShown() {
    let (library, _) = makeLibrary(important)
    library.show(.priorities)
    library.togglePriority(.important)
    library.complete(TaskID("t1"))

    library.completedWindow = .all

    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.completedTaskIDs.isEmpty)
  }

  @Test("a task that does not repeat leaves the list when done")
  func aTaskThatDoesNotRepeatLeaves() {
    let (library, _) = makeLibrary([
      captured("t1", "pay tax", lamport: 1), prioritized("t1", as: .important, lamport: 2),
    ])
    library.show(.priorities)
    library.togglePriority(.important)

    library.complete(TaskID("t1"))

    #expect(library.tasks.isEmpty)
  }

  @Test("doing it again adds another entry to the same task")
  func doingItAgainAddsAnotherEntry() {
    let (library, _) = makeLibrary(important)
    library.show(.priorities)
    library.togglePriority(.important)
    library.complete(TaskID("t1"))

    library.complete(TaskID("t1"))

    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.entries(of: TaskID("t1")).filter { $0.isDone == true }.count == 2)
    #expect(library.entries(of: TaskID("t1")).filter { $0.isDone != true }.count == 1)
  }
}
