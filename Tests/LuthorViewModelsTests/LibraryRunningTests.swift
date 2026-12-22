import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = [], now: @escaping @Sendable () -> Int) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: now)
  library.reload()
  library.show(.today)
  return library
}

private let planned = [
  captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
  estimated("t1", as: 60, lamport: 3), scheduled("t1", on: "2026-10-19", lamport: 4),
]

@MainActor
@Suite("When a task is started and stopped now")
struct RunningViewModelTests {
  @Test("starting it gives it the time now as its start, and it is running")
  func startingGivesItTheTimeNow() {
    let library = makeLibrary(planned) { 600 }

    #expect(!library.isRunning(TaskID("t1")))
    library.startNow(TaskID("t1"))

    #expect(library.plan.entries.first?.start == 600)
    #expect(library.isRunning(TaskID("t1")))
  }

  @Test("stopping it logs the sitting, ending its block now, and the task stays open")
  func stoppingLogsTheSitting() {
    let clock = Clock(600)
    let library = makeLibrary(planned) { clock.minute }
    library.startNow(TaskID("t1"))
    clock.minute = 645

    library.stopNow(TaskID("t1"))

    #expect(library.planDone.map(\.entry.task.id) == [TaskID("t1")])
    #expect(library.planDone.map(\.start) == [600])
    #expect(library.planDone.map(\.end) == [645])
    #expect(library.tasks.map(\.id) == [TaskID("t1")])
    #expect(library.entries(of: TaskID("t1")).map(\.minutes) == [45])
    #expect(!library.isRunning(TaskID("t1")))
    library.show(.review)
    #expect(library.review.done.first?.loggedMinutes == 45)
  }

  @Test("the minutes of the run are added to time already logged for the task that day")
  func theRunAddsToLoggedTime() {
    let clock = Clock(600)
    let library = makeLibrary(planned) { clock.minute }
    library.logTime(TaskID("t1"), minutes: 10)
    library.startNow(TaskID("t1"))
    clock.minute = 645

    library.stopNow(TaskID("t1"))

    library.show(.review)
    #expect(library.review.done.first?.loggedMinutes == 55)
  }

  @Test("stopping a step leaves the other steps of the task where they are")
  func otherStepsStay() {
    let clock = Clock(600)
    let library = makeLibrary(planned) { clock.minute }
    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 600, aEnd: 630, bStart: 700, bEnd: 730), deferring: false)
    library.startNow(TaskID("t1"))
    clock.minute = 620

    library.stopNow(TaskID("t1"))

    #expect(library.planDone.map(\.entry.task.id) == [TaskID("t1")])
    #expect(library.planSlots.map(\.start) == [700])
    #expect(library.planSlots.map(\.end) == [730])
  }

  @Test("it is not running before its start time, nor on another day")
  func itIsNotRunningBeforeItsStart() {
    let library = makeLibrary(planned + [startSet("t1", 900, on: "2026-10-19", lamport: 5)]) { 600 }

    #expect(!library.isRunning(TaskID("t1")))
  }

  @Test("another day cannot be started")
  func anotherDayCannotBeStarted() {
    let library = makeLibrary(planned) { 600 }
    library.showDay(date("2026-10-20"))

    library.startNow(TaskID("t1"))
    library.showDay(monday)

    #expect(library.plan.entries.first?.start == nil)
  }
}

/// A clock a test can move.
private final class Clock: @unchecked Sendable {
  var minute: Int
  init(_ minute: Int) { self.minute = minute }
}

@MainActor
@Suite("When the review of a day is closed")
struct ReviewPrefillViewModelTests {
  @Test("a done task with an estimate and no time logged is logged at its estimate")
  func aDoneTaskIsLoggedAtItsEstimate() {
    let library = makeLibrary(planned + [completed("t1", lamport: 5)]) { 600 }

    library.reviewDay(note: "")

    library.show(.review)
    #expect(library.review.done.first?.loggedMinutes == 60)
  }

  @Test("time already logged is left alone")
  func timeAlreadyLoggedIsLeftAlone() {
    let library = makeLibrary(planned + [completed("t1", lamport: 5)]) { 600 }
    library.logTime(TaskID("t1"), minutes: 45)

    library.reviewDay(note: "")

    library.show(.review)
    #expect(library.review.done.first?.loggedMinutes == 45)
  }
}

@MainActor
@Suite("When a task is stopped after its estimated end")
struct RunningOverrunTests {
  @Test("the block grows to now and the next task keeps its place if there is room")
  func itGrowsToNow() {
    let events =
      planned + [
        taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-19", lamport: 5),
        captured("t2", "next", lamport: 6), estimated("t2", as: 60, lamport: 7),
        scheduled("t2", on: "2026-10-19", lamport: 8),
        taskBlockSet("b2", task: "t2", 705, 765, on: "2026-10-19", lamport: 9),
      ]
    let clock = Clock(699)
    let library = makeLibrary(events) { clock.minute }

    #expect(library.isRunning(TaskID("t1")))
    library.stopNow(TaskID("t1"))

    #expect(library.planDone.map(\.start) == [600])
    #expect(library.planDone.map(\.end) == [699])
    #expect(library.planSlots.first { $0.entry.task.id == TaskID("t2") }?.start == 705)
  }

  @Test("the next task moves along when the new end overlaps it")
  func theNextTaskMovesAlong() {
    let events =
      planned + [
        taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-19", lamport: 5),
        captured("t2", "next", lamport: 6), estimated("t2", as: 60, lamport: 7),
        scheduled("t2", on: "2026-10-19", lamport: 8),
        taskBlockSet("b2", task: "t2", 665, 725, on: "2026-10-19", lamport: 9),
      ]
    let clock = Clock(690)
    let library = makeLibrary(events) { clock.minute }

    library.stopNow(TaskID("t1"))

    #expect(library.planDone.map(\.end) == [690])
    #expect(library.planSlots.first { $0.entry.task.id == TaskID("t2") }?.start == 690)
  }

  @Test("one undo takes back a stop, and redo does it again")
  func oneUndoTakesBackAStop() {
    let clock = Clock(600)
    let library = makeLibrary(planned) { clock.minute }
    library.startNow(TaskID("t1"))
    clock.minute = 645
    library.stopNow(TaskID("t1"))

    library.undo()

    #expect(library.planDone.isEmpty)
    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.plan.entries.first?.start == 600)

    library.redo()

    #expect(library.planDone.map(\.end) == [645])
  }
}
