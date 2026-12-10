import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(_ events: [EventEnvelope] = []) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { monday })
  library.reload()
  return (library, log)
}

private let oneTask = [captured("t1", "pay tax", lamport: 1)]

@MainActor
@Suite("When a due date is set in the window")
struct LibraryDueDateTests {
  @Test("it is written as a hard deadline or a target date, and the task reads it back")
  func itIsWrittenAndRead() {
    let (library, log) = makeLibrary(oneTask)

    library.setDue(TaskID("t1"), to: date("2026-10-23"), isHard: false)

    #expect(log.events.last == dueSet("t1", on: "2026-10-23", hard: false, id: "id-1", lamport: 2))
    #expect(library.dueDate(of: TaskID("t1")) == DueDate(date: date("2026-10-23"), isHard: false))
  }

  @Test("a task that is not open changes nothing")
  func aTaskThatIsNotOpenChangesNothing() {
    let (library, log) = makeLibrary(oneTask)

    library.setDue(TaskID("t9"), to: date("2026-10-23"), isHard: true)

    #expect(log.events == oneTask)
    #expect(library.dueDate(of: TaskID("t9")) == nil)
  }

  @Test("OK on a card keeps a due date and clears it, and writes nothing when it is unchanged")
  func okOnACardKeepsAndClearsADueDate() {
    let (library, log) = makeLibrary(oneTask)
    let due = DueDate(date: date("2026-10-23"), isHard: true)

    library.editCard(.task(TaskID("t1")))
    library.saveCard(
      ofTask: TaskID("t1"), TaskCardDraft(title: "pay tax", priority: nil, estimate: nil, due: due, notes: ""))
    #expect(library.dueDate(of: TaskID("t1")) == due)
    #expect(library.editingCard == nil)

    let written = log.events.count
    library.editCard(.task(TaskID("t1")))
    library.saveCard(
      ofTask: TaskID("t1"), TaskCardDraft(title: "pay tax", priority: nil, estimate: nil, due: due, notes: ""))
    #expect(log.events.count == written)

    library.editCard(.task(TaskID("t1")))
    library.saveCard(
      ofTask: TaskID("t1"), TaskCardDraft(title: "pay tax", priority: nil, estimate: nil, due: nil, notes: ""))
    #expect(library.dueDate(of: TaskID("t1")) == nil)
  }

  @Test("a hard deadline that is due puts the task first among Today's candidates")
  func aDueHardDeadlinePutsTheTaskFirst() {
    let (library, _) = makeLibrary(
      oneTask + [
        prioritized("t1", as: .important, lamport: 2), captured("t2", "write report", lamport: 3),
        prioritized("t2", as: .important, lamport: 4),
      ])
    library.show(.today)
    #expect(library.tasks.map(\.title) == ["pay tax", "write report"])

    library.setDue(TaskID("t2"), to: monday, isHard: true)

    #expect(library.tasks.map(\.title) == ["write report", "pay tax"])
  }
}

@MainActor
@Suite("When a time of day is set on the card")
struct LibraryCardTimesTests {
  @Test("a due time is written on the due date, and the task reads it back")
  func aDueTimeIsWrittenAndRead() {
    let (library, log) = makeLibrary(oneTask + [dueSet("t1", on: "2026-10-23", lamport: 2)])

    library.setDueTime(TaskID("t1"), to: 14 * 60)

    #expect(log.events.last == dueSet("t1", on: "2026-10-23", minute: 840, id: "id-1", lamport: 3))
    #expect(library.dueDate(of: TaskID("t1"))?.minute == 840)
  }

  @Test("a due time on a task with no due date gives it today's date with that time")
  func aDueTimeGivesTheTaskTodaysDate() {
    let (library, _) = makeLibrary(oneTask)

    library.setDueTime(TaskID("t1"), to: 840)

    #expect(library.dueDate(of: TaskID("t1"))?.date == monday)
    #expect(library.dueDate(of: TaskID("t1"))?.minute == 840)
  }

  @Test("a planned task starts at the time given, on its day, and reads it back")
  func aPlannedTaskStartsAtTheTimeGiven() {
    let (library, log) = makeLibrary(oneTask + [scheduled("t1", on: "2026-10-21", lamport: 2)])

    library.setPlannedStart(TaskID("t1"), to: 9 * 60 + 15)

    guard case .blockSet(let block)? = log.events.last?.payload else {
      Issue.record("the start was not written as a block")
      return
    }
    #expect(block.start == 555)
    #expect(block.date == date("2026-10-21"))
    #expect(library.plannedStart(of: TaskID("t1")) == 555)
  }

  @Test("clearing the start leaves the task planned for the day")
  func clearingTheStartLeavesTheTaskPlanned() {
    let (library, _) = makeLibrary(
      oneTask + [scheduled("t1", on: "2026-10-21", lamport: 2), startSet("t1", 555, on: "2026-10-21", lamport: 3)])

    library.setPlannedStart(TaskID("t1"), to: nil)

    #expect(library.plannedStart(of: TaskID("t1")) == nil)
    #expect(library.scheduledDate(of: TaskID("t1")) == date("2026-10-21"))
  }

  @Test("a start given to a task planned for no day plans it for today at that time")
  func aStartPlansAnUnplannedTaskForToday() {
    let (library, _) = makeLibrary(oneTask)

    library.setPlannedStart(TaskID("t1"), to: 555)

    #expect(library.scheduledDate(of: TaskID("t1")) == monday)
    #expect(library.plannedStart(of: TaskID("t1")) == 555)
  }

  @Test("moving a planned task to another day from its card keeps its start time")
  func movingAPlannedTaskKeepsItsStart() {
    let (library, _) = makeLibrary(
      oneTask + [scheduled("t1", on: "2026-10-21", lamport: 2), startSet("t1", 555, on: "2026-10-21", lamport: 3)])

    library.schedule(TaskID("t1"), on: date("2026-10-22"), keepingStart: true)

    #expect(library.scheduledDate(of: TaskID("t1")) == date("2026-10-22"))
    #expect(library.plannedStart(of: TaskID("t1")) == 555)
  }
}

@MainActor
@Suite("When a task is held back until a start date in the window")
struct LibraryDeferUntilTests {
  @Test("it is written, and the task reads it back")
  func itIsWrittenAndRead() {
    let (library, log) = makeLibrary(oneTask + [prioritized("t1", as: .important, lamport: 2)])

    library.setDeferUntil(TaskID("t1"), to: date("2026-10-21"))

    #expect(log.events.last == deferUntilSet("t1", on: "2026-10-21", id: "id-1", lamport: 3))
    #expect(library.deferUntil(of: TaskID("t1")) == date("2026-10-21"))
  }

  @Test("clearing it writes a clearing event")
  func clearingItWritesAClearingEvent() {
    let (library, log) = makeLibrary(oneTask + [deferUntilSet("t1", on: "2026-10-21", lamport: 2)])

    library.clearDeferUntil(TaskID("t1"))

    #expect(log.events.last == deferUntilSet("t1", on: nil, id: "id-1", lamport: 3))
    #expect(library.deferUntil(of: TaskID("t1")) == nil)
  }

  @Test("a task that is not open changes nothing")
  func aTaskThatIsNotOpenChangesNothing() {
    let (library, log) = makeLibrary(oneTask)

    library.setDeferUntil(TaskID("t9"), to: date("2026-10-21"))

    #expect(log.events == oneTask)
  }

  @Test("undo puts the old start date back")
  func undoPutsTheOldStartDateBack() {
    let (library, _) = makeLibrary(oneTask)

    library.setDeferUntil(TaskID("t1"), to: date("2026-10-21"))
    library.undo()

    #expect(library.deferUntil(of: TaskID("t1")) == nil)
  }
}
