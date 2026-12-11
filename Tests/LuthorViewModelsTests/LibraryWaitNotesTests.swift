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

/// The notes of a task wherever the day lists it.
@MainActor
private func notes(of task: TaskID, in library: LibraryViewModel) -> String? {
  let listed =
    library.waiting.map(\.task) + library.plan.candidates.map(\.task) + library.plan.entries.map(\.task)
    + library.carryOver.map(\.entry.task)
  return listed.first { $0.id == task }?.notes
}

@MainActor
@Suite("When a task is waited for and taken back")
struct WaitNotesViewModelTests {
  @Test("each adds a dated note to the task, and undo removes each")
  func eachAddsADatedNote() {
    let library = makeLibrary()
    let task = TaskID("t1")
    func notes() -> [String] {
      let found = (library.waiting.map(\.task) + library.plan.candidates.map(\.task)).first { $0.id == task }
      return NoteBullets.bullets(in: found?.notes)
    }

    library.delegate(task, to: "Sam", followUp: nil)
    #expect(notes() == ["2026-10-19 waiting for Sam"])
    #expect(library.isWaiting(task))

    library.reclaim(task)
    #expect(notes() == ["2026-10-19 waiting for Sam", "2026-10-19 stopped waiting for Sam"])
    #expect(!library.isWaiting(task))

    library.undo()
    #expect(notes() == ["2026-10-19 waiting for Sam"])
    #expect(library.isWaiting(task))

    library.undo()
    #expect(notes().isEmpty)
    #expect(!library.isWaiting(task))
  }

  @Test(
    "planning a waiting task adds the note that it stopped waiting, and undo takes both back", arguments: Way.allCases)
  func planningAWaitingTaskAddsTheStopNote(_ way: Way) {
    let library = makeLibrary()
    let task = TaskID("t1")
    library.delegate(task, to: "Sam", followUp: nil)

    way.plan(task, in: library)

    #expect(!library.isWaiting(task))
    #expect(
      NoteBullets.bullets(in: notes(of: task, in: library)) == [
        "2026-10-19 waiting for Sam", "2026-10-19 stopped waiting for Sam",
      ])
    library.undo()
    #expect(library.isWaiting(task))
    #expect(NoteBullets.bullets(in: notes(of: task, in: library)) == ["2026-10-19 waiting for Sam"])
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
