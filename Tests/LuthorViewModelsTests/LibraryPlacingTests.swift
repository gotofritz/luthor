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

/// A clock a test can move.
private final class Clock: @unchecked Sendable {
  var minute: Int
  init(_ minute: Int) { self.minute = minute }
}

@MainActor
@Suite("When a task is dropped on the place of another")
struct DropOnAnotherViewModelTests {
  @Test("the other moves out of the way and keeps its new place")
  func theOtherKeepsItsNewPlace() {
    let events =
      planned + [
        startSet("t1", 600, on: "2026-10-19", lamport: 5),
        captured("t2", "next", lamport: 6), estimated("t2", as: 30, lamport: 7),
        scheduled("t2", on: "2026-10-19", lamport: 8), startSet("t2", 800, on: "2026-10-19", lamport: 9),
      ]
    let library = makeLibrary(events) { 0 }

    library.place(TaskID("t2"), atMinute: 620)

    let slots = library.planSlots
    #expect(slots.first { $0.entry.task.id == TaskID("t2") }?.start == 620)
    #expect(slots.first { $0.entry.task.id == TaskID("t1") }?.start == 650)
    #expect(library.plan.entries.first { $0.task.id == TaskID("t1") }?.start == 650)
  }

  @Test("while it is dragged over, the others show making room")
  func theOthersMakeRoomWhileDragging() {
    let events =
      planned + [
        startSet("t1", 600, on: "2026-10-19", lamport: 5),
        captured("t2", "next", lamport: 6), estimated("t2", as: 30, lamport: 7),
        scheduled("t2", on: "2026-10-19", lamport: 8), startSet("t2", 800, on: "2026-10-19", lamport: 9),
      ]
    let library = makeLibrary(events) { 0 }

    library.dragPreview = (TaskID("t2"), 620)

    #expect(library.planSlots.first { $0.entry.task.id == TaskID("t1") }?.start == 650)
    #expect(library.plan.entries.first { $0.task.id == TaskID("t1") }?.start == 600)
  }
}

@MainActor
@Suite("When a block of untracked time is dropped on a task")
struct DropBlockOnTaskViewModelTests {
  private let events =
    planned + [
      startSet("t1", 600, on: "2026-10-19", lamport: 5),
      blockSet("b1", "Lunch", 720, 780, on: "2026-10-19", lamport: 6),
    ]

  @Test("the task moves out of the way and keeps its new place")
  func theTaskKeepsItsNewPlace() {
    let library = makeLibrary(events) { 0 }

    library.moveBlock(BlockID("b1"), toStart: 630)

    #expect(library.planSlots.first?.start == 690)
    #expect(library.plan.entries.first?.start == 690)
  }

  @Test("while it is dragged over the task, the task shows making room")
  func theTaskMakesRoomWhileDragging() {
    let library = makeLibrary(events) { 0 }

    library.previewBlock(BlockID("b1"), toStart: 630)

    #expect(library.planBlocks.first?.start == 630)
    #expect(library.planSlots.first?.start == 690)
    #expect(library.plan.entries.first?.start == 600)
  }
}

@MainActor
@Suite("When a task is dropped on a block of untracked time")
struct DropTaskOnBlockViewModelTests {
  private let events =
    planned + [
      startSet("t1", 900, on: "2026-10-19", lamport: 5),
      blockSet("b1", "Lunch", 720, 780, on: "2026-10-19", lamport: 6),
    ]

  @Test("the block moves out of the way and keeps its new place")
  func theBlockKeepsItsNewPlace() {
    let library = makeLibrary(events) { 0 }

    library.place(TaskID("t1"), atMinute: 700)

    #expect(library.planBlocks.first?.start == 760)
    #expect(library.plan.blocks.first?.start == 760)
    #expect(library.plan.blocks.first?.end == 820)
  }

  @Test("while the task is dragged over it, the block shows making room")
  func theBlockMakesRoomWhileDragging() {
    let library = makeLibrary(events) { 0 }

    library.dragPreview = (TaskID("t1"), 700)

    #expect(library.planBlocks.first?.start == 760)
    #expect(library.plan.blocks.first?.start == 720)
  }
}

@MainActor
@Suite("When a planned task is given a start and an end")
struct SetTimesViewModelTests {
  @Test("the start is its start and the minutes between are its estimate")
  func theEndSetsTheEstimate() {
    let library = makeLibrary(planned) { 0 }

    library.setTimes(TaskID("t1"), start: 600, end: 645)

    #expect(library.planSlots.first?.start == 600)
    #expect(library.planSlots.first?.end == 645)
    #expect(library.plan.entries.first?.minutes == 45)
  }

  @Test("an end that is not after the start changes nothing")
  func anEndBeforeTheStartChangesNothing() {
    let library = makeLibrary(planned) { 0 }

    library.setTimes(TaskID("t1"), start: 600, end: 600)

    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.plan.entries.first?.start == nil)
  }
}

@MainActor
@Suite("When a task is done on and off through the day")
struct SessionViewModelTests {
  @Test("a session takes its minutes from the task's own block, and the estimate stays")
  func aSessionTakesItsMinutes() {
    let library = makeLibrary(planned) { 0 }

    library.addSession(of: TaskID("t1"), start: 540, end: 570)

    #expect(library.planSessions.map(\.start) == [540])
    #expect(library.planSessions.map(\.end) == [570])
    #expect(library.planSlots.first?.entry.minutes == 30)
    #expect(library.plan.entries.first?.minutes == 60)
  }

  @Test("a session dropped on another's place wins it and the other moves to the end of it")
  func aSessionPushesAnother() {
    let library = makeLibrary(planned) { 0 }
    library.addSession(of: TaskID("t1"), start: 540, end: 570)
    library.addSession(of: TaskID("t1"), start: 600, end: 630)
    let moved = library.plan.sessions.last

    library.placeSession(moved?.id ?? SessionID("none"), atMinute: 550)

    #expect(library.planSessions.map(\.start) == [550, 580])
    #expect(library.plan.sessions.map(\.start).sorted() == [550, 580])
  }

  @Test("removing a session takes its minutes with it, and the task's own block stays as it was")
  func removingTakesTheMinutesWithIt() {
    let library = makeLibrary(planned) { 0 }
    library.addSession(of: TaskID("t1"), start: 540, end: 570)

    library.removeSession(library.plan.sessions.first?.id ?? SessionID("none"))

    #expect(library.planSessions.isEmpty)
    #expect(library.planSlots.first?.entry.minutes == 30)
    #expect(library.plan.entries.first?.minutes == 30)
  }

  @Test("a session that takes the whole estimate leaves no block of the task's own")
  func aWholeSessionLeavesNoOwnBlock() {
    let library = makeLibrary(planned) { 0 }

    library.addSession(of: TaskID("t1"), start: 540, end: 600)

    #expect(library.planSlots.isEmpty)
    #expect(library.planSessions.count == 1)
  }

  @Test("setting the times of the task's own block keeps its sessions in the estimate")
  func theEstimateKeepsTheSessions() {
    let library = makeLibrary(planned) { 0 }
    library.addSession(of: TaskID("t1"), start: 540, end: 570)

    library.setTimes(TaskID("t1"), start: 600, end: 645)

    #expect(library.plan.entries.first?.minutes == 75)
  }
}

@MainActor
@Suite("When a planned task is done in the window")
struct DoneOnTheCalendarViewModelTests {
  @Test("a task that followed the others keeps the place it had")
  func aFlowingTaskKeepsItsPlace() {
    let library = makeLibrary(planned) { 0 }
    let before = library.planSlots.first?.start

    library.complete(TaskID("t1"))

    #expect(library.planDone.map(\.start) == [before ?? -1])
    #expect(library.planSlots.isEmpty)
  }

  @Test("a task dropped on it lands after it")
  func aDroppedTaskLandsAfterIt() {
    let events =
      planned + [
        captured("t2", "next", lamport: 6), estimated("t2", as: 30, lamport: 7),
        scheduled("t2", on: "2026-10-19", lamport: 8),
      ]
    let library = makeLibrary(events) { 0 }
    library.place(TaskID("t1"), atMinute: 600)
    library.complete(TaskID("t1"))

    library.place(TaskID("t2"), atMinute: 620)

    #expect(library.planDone.map(\.start) == [600])
    #expect(library.planSlots.first?.start == 660)
  }

  @Test("reopening it puts it back among the planned tasks")
  func reopeningPutsItBack() {
    let library = makeLibrary(planned) { 0 }
    library.complete(TaskID("t1"))

    library.reopen(TaskID("t1"))

    #expect(library.planDone.isEmpty)
    #expect(library.plan.entries.map(\.task.id) == [TaskID("t1")])
  }
}
