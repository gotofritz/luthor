import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
private func makeLibrary() -> LibraryViewModel {
  let log = InMemoryEventLog([
    captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
    estimated("t1", as: 60, lamport: 3),
  ])
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { date("2026-10-19") },
    now: { 0 })
  library.reload()
  library.show(.today)
  return library
}

/// The text of the entries of a task.
@MainActor
private func entryTexts(of task: TaskID, in library: LibraryViewModel) -> [String] {
  library.entries(of: task).map(\.text)
}

@MainActor
@Suite("When a task is waited for and taken back")
struct WaitNotesViewModelTests {
  @Test(
    "each makes the task multiple and adds an entry to it, and undo removes each",
    .scenario("day-planning", "Delegating makes the task multiple"),
    .scenario("day-planning", "Undoing a wait"))
  func eachAddsAnEntry() {
    let library = makeLibrary()
    let task = TaskID("t1")

    library.delegate(task, to: "Sam", followUp: nil)
    #expect(entryTexts(of: task, in: library) == ["waiting for Sam"])
    #expect(library.mode(of: task) == .multiple)
    #expect(library.isWaiting(task))

    library.reclaim(task)
    #expect(entryTexts(of: task, in: library) == ["waiting for Sam", "stopped waiting for Sam"])
    #expect(!library.isWaiting(task))

    library.undo()
    #expect(entryTexts(of: task, in: library) == ["waiting for Sam"])
    #expect(library.isWaiting(task))

    library.undo()
    #expect(entryTexts(of: task, in: library).isEmpty)
    #expect(library.mode(of: task) == .standalone)
    #expect(!library.isWaiting(task))
  }

  @Test(
    "planning a waiting task adds the entry that it stopped waiting, and undo takes both back",
    .scenario("day-planning", "Reclaiming makes the task multiple"),
    arguments: Way.allCases)
  func planningAWaitingTaskAddsTheStopEntry(_ way: Way) {
    let library = makeLibrary()
    let task = TaskID("t1")
    library.delegate(task, to: "Sam", followUp: nil)

    way.plan(task, in: library)

    #expect(!library.isWaiting(task))
    // Planning a multiple task also gives it the dash entry a block makes, so only the first two are looked at.
    #expect(entryTexts(of: task, in: library).prefix(2) == ["waiting for Sam", "stopped waiting for Sam"])
    library.undo()
    #expect(library.isWaiting(task))
    #expect(entryTexts(of: task, in: library) == ["waiting for Sam"])
  }

  @Test(
    "a task that is handed over today is in the Done column of today's review",
    .scenario("day-planning", "Delegating makes the task multiple"))
  func aTaskHandedOverIsDoneToday() {
    let library = makeLibrary()
    library.delegate(TaskID("t1"), to: "Sam", followUp: nil)

    library.show(.review)

    #expect(library.review.done.map(\.task.id.rawValue) == ["t1"])
  }
}

@MainActor
@Suite("When the menu of a task is built")
struct WaitMenuViewModelTests {
  @Test(
    "it offers Wait for… until the task waits and Stop Waiting while it does, never both",
    .scenario("day-planning", "Wait menu while waiting"))
  func itOffersOneOfTheTwo() {
    let library = makeLibrary()
    let task = TaskID("t1")
    #expect(library.waitMenuChoice(of: task) == .waitFor)

    library.delegate(task, to: "Sam", followUp: nil)
    #expect(library.waitMenuChoice(of: task) == .stopWaiting)

    library.reclaim(task)
    #expect(library.waitMenuChoice(of: task) == .waitFor)
  }
}

/// Each way of planning a task, the day shown being today.
enum Way: String, CaseIterable, CustomTestStringConvertible {
  case anotherDay = "planning it for another day"
  case continueNow = "Continue Now"
  case addToPlan = "adding it to the plan"
  case dropOnCalendar = "dropping it on the calendar"
  case startTime = "giving it a start time"

  var testDescription: String { rawValue }

  @MainActor
  func plan(_ task: TaskID, in library: LibraryViewModel) {
    switch self {
    case .anotherDay: library.schedule(task, on: date("2026-10-21"))
    case .continueNow: library.schedule(task, on: library.today)
    case .addToPlan: library.addToPlan(task)
    case .dropOnCalendar: library.place(task, atMinute: 600)
    case .startTime: library.setPlannedStart(task, to: 600)
    }
  }
}
