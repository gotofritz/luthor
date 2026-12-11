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
}
