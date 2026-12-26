import LuthorDomain
import LuthorTestSupport
import Testing

private func step(after log: [EventEnvelope], _ events: [EventEnvelope]) -> UndoStep? {
  LibraryState.replay(log).undoStep(for: events.map(\.payload))
}

private let base = [captured("t1", "call bank", lamport: 1)]

/// The state after the events were done and then taken back, and the state before: a task's plan is its entries, so
/// what an undo has to bring back is read from the state rather than from the events.
private func takenBack(after log: [EventEnvelope], _ events: [EventEnvelope]) -> (
  before: LibraryState, undone: LibraryState
) {
  let before = LibraryState.replay(log)
  guard let undo = before.undoStep(for: events.map(\.payload)) else { return (before, before) }
  func wrap(_ payloads: [EventPayload], from lamport: UInt64) -> [EventEnvelope] {
    payloads.enumerated().map { index, payload in
      EventEnvelope(
        id: EventID("undo-\(lamport)-\(index)"), deviceID: DeviceID("mac"), lamport: lamport + UInt64(index),
        payload: payload)
    }
  }
  let done = events.enumerated().map {
    EventEnvelope(
      id: $1.id, deviceID: $1.deviceID, lamport: 1000 + UInt64($0), payload: $1.payload)
  }
  return (before, LibraryState.replay(log + done + wrap(undo.backward, from: 2000)))
}

@Suite("When a command is taken back")
struct UndoStepTests {
  @Test(
    "planning a someday task is undone in one step, restoring its priority and an empty day",
    .scenario("day-planning", "A someday task is promoted in one step"))
  func planningASomedayTaskIsUndoneInOneStep() throws {
    let log = base + [prioritized("t1", as: .someday)]
    let events = try Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
      .schedule(taskID: TaskID("t1"), on: date("2026-10-20"), log: log)

    let undone = takenBack(after: log, events).undone

    #expect(undone.context(.default).openTasks.first { $0.id == TaskID("t1") }?.priority == .someday)
    #expect(undone.scheduledDate(of: TaskID("t1")) == nil)
  }

  @Test("completing a task is undone by reopening it", .scenario("undo-redo", "Completion is undone by reopening"))
  func completionIsUndoneByReopening() {
    let undo = step(after: base, [completed("t1")])

    #expect(undo?.backward == [reopened("t1").payload])
    #expect(undo?.forward == [completed("t1").payload])
  }

  @Test(
    "dropping a task planned for a day puts it back on that day", .scenario("undo-redo", "A dropped task keeps its day")
  )
  func droppingIsUndoneWithItsDay() {
    let log = base + [scheduled("t1", on: "2026-10-20")]

    #expect(step(after: log, [dropped("t1")])?.backward == [reopened("t1").payload])
    #expect(takenBack(after: log, [dropped("t1")]).undone.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
  }

  @Test("a priority is put back to the one before, or none")
  func priorityIsPutBack() {
    let log = base + [prioritized("t1", as: .important)]

    let toSomeday = step(after: log, [prioritized("t1", as: .someday)])
    let fromNone = step(after: base, [prioritized("t1", as: .critical)])

    #expect(toSomeday?.backward == [prioritized("t1", as: .important).payload])
    #expect(fromNone?.backward == [prioritized("t1", as: nil).payload])
  }

  @Test("an estimate is put back to the one before")
  func estimateIsPutBack() {
    let log = base + [estimated("t1", as: 15)]

    #expect(step(after: log, [estimated("t1", as: 60)])?.backward == [estimated("t1", as: 15).payload])
  }

  @Test("a task planned for a day is put back on its day, or off any day")
  func scheduleIsPutBack() {
    let planned = base + [scheduled("t1", on: "2026-10-20")]

    let rescheduled = takenBack(after: planned, [scheduled("t1", on: "2026-10-21")])
    let newlyPlanned = takenBack(after: base, [scheduled("t1", on: "2026-10-21")])
    let taken = takenBack(after: planned, [unscheduled("t1")])

    #expect(rescheduled.undone.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
    #expect(newlyPlanned.undone.scheduledDate(of: TaskID("t1")) == nil)
    #expect(taken.undone.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
  }

  @Test("sending a task to someday is undone in reverse order, restoring both its day and priority")
  func severalEventsAreUndoneInReverse() {
    let log = base + [prioritized("t1", as: .critical), scheduled("t1", on: "2026-10-20")]
    let events = [unscheduled("t1"), prioritized("t1", as: .someday)]

    let undone = takenBack(after: log, events).undone
    #expect(undone.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
    #expect(undone.context(.default).openTasks.first?.priority == .critical)
  }

  @Test("a move is put back under the project it was in")
  func moveIsPutBack() {
    let unfiled = EventEnvelope(
      id: EventID("unfile"), deviceID: DeviceID("mac"), lamport: 4,
      payload: .taskMoved(TaskMoved(taskID: TaskID("t1"), parentID: nil)))
    let log = [
      projectCreated("p1", "Trip", lamport: 1), captured("t1", "flights", lamport: 2),
      moved("t1", to: "p1", lamport: 3),
    ]

    #expect(step(after: log, [unfiled])?.backward == [moved("t1", to: "p1").payload])
  }

  @Test("a due date and a title are put back")
  func dueDateAndTitleArePutBack() {
    let log = base + [dueSet("t1", on: "2026-11-01", hard: true)]

    #expect(
      step(after: log, [dueSet("t1", on: "2026-12-01", hard: false)])?.backward == [
        dueSet("t1", on: "2026-11-01", hard: true).payload
      ])
    let rename = step(after: base, [renamed("t1", to: "ring bank")])
    #expect(rename?.backward == [renamed("t1", to: "call bank").payload])
  }

  @Test("tagging is undone by untagging and untagging by tagging")
  func taggingIsUndone() {
    let log = base + [tagCreated("g1", "home"), tagged("t1", with: "g1")]

    let tagging = step(after: base + [tagCreated("g1", "home")], [tagged("t1", with: "g1")])
    let untagging = step(after: log, [untagged("t1", from: "g1")])

    #expect(tagging?.backward == [untagged("t1", from: "g1").payload])
    #expect(untagging?.backward == [tagged("t1", with: "g1").payload])
  }

  @Test(
    "a task captured is taken back by deleting it, and cannot be done again",
    .scenario("undo-redo", "A capture is undone by deleting"))
  func capturingIsUndoneByDeleting() {
    let taken = step(after: [], [captured("t2", "new")])

    #expect(taken?.backward == [.taskDeleted(TaskDeleted(taskID: TaskID("t2")))])
    #expect(taken?.isRedoable == false)
  }

  @Test("a task duplicated is taken back by deleting the copy, and cannot be done again")
  func duplicatingIsUndoneByDeletingTheCopy() {
    let taken = step(after: base, [duplicated("t1", as: "t2")])

    #expect(taken?.backward == [.taskDeleted(TaskDeleted(taskID: TaskID("t2")))])
    #expect(taken?.isRedoable == false)
  }

  @Test("a duplication that made nothing, as its copy exists already, is not taken back")
  func aDuplicationThatMadeNothingIsNotTakenBack() {
    #expect(step(after: base + [captured("t2", "other", lamport: 2)], [duplicated("t1", as: "t2")]) == nil)
  }

  @Test("moving a task to a context that does not exist cannot be taken back, as it did nothing")
  func movingToAMissingContextIsNotTakenBack() {
    #expect(step(after: base, [movedToContext("t1", toContext: "gone")]) == nil)
  }

  @Test("a command that captures nothing can be done again")
  func otherCommandsAreRedoable() {
    #expect(step(after: base, [renamed("t1", to: "other")])?.isRedoable == true)
  }
}

@Suite("When putting the children of a project in order is taken back")
struct ChildOrderUndoTests {
  @Test("the order before is put back")
  func orderIsPutBack() {
    let log = [
      projectCreated("p1", "Errands", lamport: 1),
      captured("t1", "a", under: "p1", lamport: 2),
      captured("t2", "b", under: "p1", lamport: 3),
    ]

    let undo = step(after: log, [childrenOrdered("p1", ["t2", "t1"])])

    #expect(undo?.backward == [childrenOrdered("p1", ["t1", "t2"]).payload])
    #expect(undo?.forward == [childrenOrdered("p1", ["t2", "t1"]).payload])
  }
}

@Suite("When a start of a planned task is taken back")
struct PlannedTimesUndoTests {
  private let planned = [captured("t1", "call bank", lamport: 1), scheduled("t1", on: "2026-10-20", lamport: 2)]

  @Test("a start is put back to the one before")
  func startIsPutBack() {
    let log = planned + [startSet("t1", 540, on: "2026-10-20", lamport: 3)]

    #expect(
      step(after: log, [startSet("t1", 600, on: "2026-10-20")])?.backward == [
        startSet("t1", 540, on: "2026-10-20").payload
      ])
  }

  @Test("a first start is put back to none")
  func firstStartIsPutBackToNone() {
    #expect(
      step(after: planned, [startSet("t1", 600, on: "2026-10-20")])?.backward == [
        startSet("t1", nil, on: "2026-10-20").payload
      ])
  }
}

@Suite("When a block is taken back")
struct BlockUndoTests {
  private let lunch = untrackedBlockSet("b1", "lunch", 720, 780, on: "2026-10-20", lamport: 1)
  private let planned = [base[0], scheduled("t1", on: "2026-10-20")]

  @Test("a new block is taken off the day")
  func newBlockIsTakenOff() {
    #expect(step(after: [], [lunch])?.backward == [blockDeleted("b1").payload])
  }

  @Test("a changed block gets its title and times back")
  func changedBlockIsPutBack() {
    let moved = untrackedBlockSet("b1", "long lunch", 700, 800, on: "2026-10-20")

    #expect(step(after: [lunch], [moved])?.backward == [lunch.payload])
  }

  @Test("a removed block is put back as it was")
  func removedBlockIsPutBack() {
    #expect(step(after: [lunch], [blockDeleted("b1")])?.backward == [lunch.payload])
  }

  @Test("a block set the old way is put back as a block of the new kind")
  func anOldBlockIsPutBackAsANewOne() {
    let old = blockSet("b1", "lunch", 720, 780, on: "2026-10-20", lamport: 1)

    #expect(step(after: [old], [blockRemoved("b1")])?.backward == [lunch.payload])
  }

  @Test("a removed block of a task is put back with its tick", .scenario("blocks", "A removed block"))
  func aTickedTaskBlockIsPutBackTicked() {
    let block = taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-20")
    let log = planned + [block, blockTicked("b1")]

    #expect(step(after: log, [blockDeleted("b1")])?.backward == [block.payload, blockTicked("b1").payload])
  }

  @Test("a tick is put back as it was, and ticking a block that is not there is not undone")
  func aTickIsPutBack() {
    let block = taskBlockSet("b1", task: "t1", 600, 660, on: "2026-10-20")

    #expect(step(after: planned + [block], [blockTicked("b1")])?.backward == [blockTicked("b1", done: false).payload])
    #expect(step(after: planned, [blockTicked("zzz")]) == nil)
  }
}

@Suite("When a command that takes a task off its day is taken back")
struct UndoStartTimeTests {
  private static let log =
    base + [scheduled("t1", on: "2026-10-20"), startSet("t1", 600, on: "2026-10-20")]

  private func restored(_ events: [EventEnvelope]) -> LibraryState {
    takenBack(after: Self.log, events).undone
  }

  private func expectDayAndStart(_ state: LibraryState) {
    #expect(state.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
    #expect(state.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == 600)
  }

  @Test("delegating is undone with the day and the time it started at")
  func delegatingIsUndoneWithItsStartTime() {
    expectDayAndStart(restored([delegated("t1", to: "Sam")]))
  }

  @Test("taking a task off its day is undone: it is on its day again (a start of the old way is forgotten)")
  func unschedulingIsUndone() {
    #expect(restored([unscheduled("t1")]).scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
  }

  @Test("dropping is undone with the time it started at")
  func droppingIsUndoneWithItsStartTime() {
    expectDayAndStart(restored([dropped("t1")]))
  }

  @Test(
    "moving a task to another day is undone: it is on its day again (a start of the old way is forgotten by the move)")
  func reschedulingIsUndone() {
    #expect(restored([scheduled("t1", on: "2026-10-22")]).scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
  }
}

@Suite("When completing a task is taken back")
struct UndoCompletionPlanningTests {
  @Test("a task planned for a day comes back on it, at its time")
  func plannedTaskComesBackOnItsDay() {
    let log = base + [scheduled("t1", on: "2026-10-20"), startSet("t1", 600, on: "2026-10-20")]

    let undone = takenBack(after: log, [completed("t1")]).undone
    #expect(step(after: log, [completed("t1")])?.backward == [reopened("t1").payload])
    #expect(undone.scheduledDate(of: TaskID("t1")) == date("2026-10-20"))
    #expect(undone.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == 600)
  }

  @Test("a task that was waiting for someone comes back waiting")
  func waitingTaskComesBackWaiting() {
    let log = base + [delegated("t1", to: "Sam", since: "2026-10-12", followUp: "2026-10-23")]

    #expect(
      step(after: log, [completed("t1")])?.backward == [
        reopened("t1").payload, delegated("t1", to: "Sam", since: "2026-10-12", followUp: "2026-10-23").payload,
      ])
  }

  @Test("a waiting task dropped comes back waiting")
  func droppedWaitingTaskComesBackWaiting() {
    let log = base + [delegated("t1", to: "Sam", since: "2026-10-12")]

    #expect(
      step(after: log, [dropped("t1")])?.backward == [
        reopened("t1").payload, delegated("t1", to: "Sam", since: "2026-10-12").payload,
      ])
  }
}
