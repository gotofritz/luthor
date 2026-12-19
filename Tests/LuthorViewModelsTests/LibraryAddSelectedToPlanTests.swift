import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(_ events: [EventEnvelope]) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), context: .default,
    today: { monday }, now: { 0 })
  library.reload()
  library.show(.today)
  return (library, log)
}

/// Three clarified tasks: an A of 60 minutes, a B of 30 and a C with no estimate.
private let clarified = [
  captured("t1", "write report", lamport: 1), prioritized("t1", as: .critical, lamport: 2),
  estimated("t1", as: 60, lamport: 3),
  captured("t2", "call bank", lamport: 4), prioritized("t2", as: .important, lamport: 5),
  estimated("t2", as: 30, lamport: 6),
  captured("t3", "tidy desk", lamport: 7), prioritized("t3", as: .optional, lamport: 8),
]

@MainActor
@Suite("When several candidates are selected together")
struct AddSelectedToPlanViewModelTests {
  @Test(
    "adding them to the plan puts them in the order the list shows them", .scenario("day-planning", "Several at once"))
  func theyJoinThePlanInListOrder() {
    let (library, _) = makeLibrary(clarified)
    // The list shows the candidates by urgency: write report (A), call bank (B), tidy desk (C).
    #expect(library.sortedCandidates.map(\.task.id.rawValue) == ["t1", "t2", "t3"])

    library.setSelection([TaskID("t3"), TaskID("t1")])
    library.addSelectedToPlan()

    #expect(library.plan.entries.map(\.task.id.rawValue) == ["t1", "t3"])
    #expect(library.plan.candidates.map(\.task.id.rawValue) == ["t2"])
  }

  @Test("they come after what the plan already holds")
  func theyComeAfterThePlan() {
    let (library, _) = makeLibrary(clarified + [scheduled("t2", on: "2026-10-19", lamport: 9)])

    library.setSelection([TaskID("t3"), TaskID("t1")])
    library.addSelectedToPlan()

    #expect(library.plan.entries.map(\.task.id.rawValue) == ["t2", "t1", "t3"])
  }

  @Test("one selected task is added alone")
  func oneTaskIsAddedAlone() {
    let (library, _) = makeLibrary(clarified)

    library.setSelection([TaskID("t2")])
    library.addSelectedToPlan()

    #expect(library.plan.entries.map(\.task.id.rawValue) == ["t2"])
  }
}
