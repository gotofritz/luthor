import LuthorDomain
import LuthorTestSupport
import Testing

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

// A log written before the plan was an entry: tasks planned for a day with no entry carrying it.
private let oldLog = [
  captured("t1", "write report", lamport: 1), scheduled("t1", on: "2026-10-19", lamport: 2),
  captured("t2", "call bank", lamport: 3), scheduled("t2", on: "2026-10-20", lamport: 4),
  entrySet("e1", task: "t2", "ask about fees", done: false, lamport: 5),
  captured("t3", "water plants", lamport: 6), scheduled("t3", on: "2026-10-21", lamport: 7),
  entrySet("e3", task: "t3", "morning", done: false, on: "2026-10-21", lamport: 8),
  captured("t4", "idea", lamport: 9),
]

@Suite("When the plan entries are added to an old log")
struct PlanEntryMigrationTests {
  @Test("each open planned task gets an unticked entry carrying its day, and the rest are left alone")
  func addsWhatIsMissing() {
    let commands = makeCommands()

    let events = commands.addPlanEntries(log: oldLog)
    let state = LibraryState.replay(oldLog + events)

    #expect(state.entries(of: TaskID("t1")).map(\.date) == [date("2026-10-19")])
    #expect(state.entries(of: TaskID("t1")).map(\.text) == ["-"])
    // The entry t2 had with no date carries the day, in place of a dash.
    #expect(state.entries(of: TaskID("t2")).map(\.text) == ["ask about fees"])
    #expect(state.entries(of: TaskID("t2")).map(\.date) == [date("2026-10-20")])
    // t3 had one already, and t4 is not planned.
    #expect(events.allSatisfy { ![TaskID("t3"), TaskID("t4")].contains(taskID(of: $0)) })
    #expect(state.entries(of: TaskID("t4")).isEmpty)
  }

  @Test("running it again writes nothing")
  func idempotent() {
    let commands = makeCommands()
    let first = commands.addPlanEntries(log: oldLog)

    #expect(commands.addPlanEntries(log: oldLog + first).isEmpty)
  }

  @Test("the plan itself does not change")
  func planStays() {
    let events = makeCommands().addPlanEntries(log: oldLog)
    let before = LibraryState.replay(oldLog)
    let after = LibraryState.replay(oldLog + events)

    for id in ["t1", "t2", "t3", "t4"] {
      #expect(after.scheduledDate(of: TaskID(id)) == before.scheduledDate(of: TaskID(id)))
    }
  }

  private func taskID(of event: EventEnvelope) -> TaskID? {
    switch event.payload {
    case .entrySet(let set): set.taskID
    default: nil
    }
  }
}
