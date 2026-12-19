import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let day = date("2026-10-19")
private let standup = ImportedEventKey(calendarID: "cal", uid: "a", occurrence: nil)

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = []) -> LibraryViewModel {
  let log = InMemoryEventLog(
    [
      captured("t1", "Prepare slides", lamport: 1), captured("t2", "Write notes", lamport: 2),
      captured("t3", "Elsewhere", context: "work", lamport: 3), completed("t2", lamport: 4),
      calendarEventImported("a", "Standup", on: "2026-10-19", from: 540, to: 570, lamport: 5),
    ] + events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { day }, now: { 0 })
  library.reload()
  return library
}

@MainActor
@Suite("When an imported event is matched in the app")
struct LibraryCalendarMatchTests {
  @Test("the event shows the task it is matched to", .scenario("calendar-matching", "The event shows its task"))
  func eventShowsItsTask() {
    let library = makeLibrary()
    library.matchEvent(standup, to: TaskID("t1"))

    #expect(library.matchedTask(of: standup)?.title == "Prepare slides")
  }

  @Test("unmatching returns it to an external commitment", .scenario("calendar-matching", "Unmatching in the window"))
  func unmatching() {
    let library = makeLibrary([calendarEventMatched("a", to: "t1", lamport: 6)])
    #expect(library.matchedTask(of: standup)?.id == TaskID("t1"))

    library.unmatchEvent(standup)

    #expect(library.matchedTask(of: standup) == nil)
  }

  @Test(
    "the candidates are the open tasks of this context, narrowed by what is typed",
    .scenario("calendar-matching", "Candidates"))
  func candidates() {
    let library = makeLibrary()

    #expect(library.matchCandidates(matching: "").map(\.title) == ["Prepare slides"])
    #expect(library.matchCandidates(matching: "  SLIDES ").map(\.title) == ["Prepare slides"])
    #expect(library.matchCandidates(matching: "notes").isEmpty)
  }

  @Test("undo takes a match back, and redo matches again", .scenario("calendar-matching", "Undo and redo"))
  func undoAndRedo() {
    let library = makeLibrary()
    library.matchEvent(standup, to: TaskID("t1"))

    library.undo()
    #expect(library.matchedTask(of: standup) == nil)
    library.redo()
    #expect(library.matchedTask(of: standup)?.id == TaskID("t1"))
  }

  @Test(
    "a task that is completed after the match stays matched",
    .scenario("calendar-matching", "A task's life after the match"))
  func taskLifeAfterTheMatch() {
    let library = makeLibrary([calendarEventMatched("a", to: "t2", lamport: 6)])

    #expect(library.matchedTask(of: standup)?.title == "Write notes")
  }
}
