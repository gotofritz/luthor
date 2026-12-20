import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary(_ events: [EventEnvelope], now: Int) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { now })
  library.reload()
  library.show(.today)
  return library
}

/// "write report" (60m) starts at 09:00 on Monday, with the time of the other tasks following.
private let reportAtNine = [
  captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
  scheduled("t1", on: "2026-10-19", lamport: 3), startSet("t1", 540, on: "2026-10-19", lamport: 4),
]

/// The form of the task "t1" with the split ticked: the split it starts with.
@MainActor
private func splitProposal(_ library: LibraryViewModel) -> TimesForm? {
  var form = library.timesForm(ofTask: TaskID("t1"))
  form?.setSplits(true)
  return form
}

@MainActor
@Suite("When a task is split in two")
struct SplitTaskTests {
  @Test(
    "under way, A ends now and B takes the rest of the time from now, keeping the estimate",
    .scenario("entries-and-steps", "Under way"))
  func underWayAEndsNow() {
    let library = makeLibrary(reportAtNine, now: 570)
    let editor = splitProposal(library)

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600))
    #expect(editor?.keepsDuration == true)
    #expect(editor?.canKeepDuration == true)
  }

  @Test(
    "not yet started, A is the first half and B the second, a minute after",
    .scenario("entries-and-steps", "Not yet started"))
  func notYetStartedSplitsInHalf() {
    let library = makeLibrary(reportAtNine, now: 480)
    let editor = splitProposal(library)

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600))
    #expect(editor?.keepsDuration == true)
  }

  @Test("already over with the estimate used up, B is a minute from now and the estimate cannot be kept")
  func overWithTheEstimateUsedUp() {
    let library = makeLibrary(reportAtNine, now: 700)
    let editor = splitProposal(library)

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 600, bStart: 700, bEnd: 701))
    #expect(editor?.keepsDuration == false)
    #expect(editor?.canKeepDuration == false)
  }

  @Test("a day other than today splits in half, as a task not yet started does")
  func anotherDaySplitsInHalf() {
    let library = makeLibrary(reportAtNine, now: 700)
    library.showNextDay()
    library.schedule(TaskID("t1"), on: monday.adding(days: 1))
    library.setTimes(TaskID("t1"), start: 540, end: 600)

    #expect(
      splitProposal(library)?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600))
  }

  @Test(
    "the task gets two steps, each with a block on the same day, and no second task",
    .scenario("entries-and-steps", "Two steps and a block each"))
  func twoStepsWithABlockEach() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 560, bStart: 600, bEnd: 630), deferring: false)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.start) == [540, 600])
    #expect(slots.map(\.end) == [560, 630])
    #expect(slots.map(\.entry.task.id) == [TaskID("t1"), TaskID("t1")])
    #expect(library.mode(of: TaskID("t1")) == .multiple)
    #expect(library.entries(of: TaskID("t1")).map(\.text) == ["Step 1", "Step 2"])
    #expect(library.tasks.map(\.id) == [TaskID("t1")])
  }

  @Test("setting the times of the block of one step leaves the other alone")
  func settingTimesOfOneBlockLeavesTheOther() throws {
    let library = makeLibrary(reportAtNine, now: 480)
    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 570, bStart: 600, bEnd: 630), deferring: false)
    let second = try #require(library.planSlots.first { $0.start == 600 }?.blockID)

    library.setBlockTimes(second, start: 615, end: 630)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.start) == [540, 615])
    #expect(slots.map(\.end) == [570, 630])
  }

  @Test(
    "a repeating task is a series, so it is not split and nothing changes", .scenario("entries-and-steps", "A series"))
  func aSeriesIsNotSplit() {
    let weekly = RepeatRule(every: 1, unit: .week)
    let library = makeLibrary(reportAtNine + [repeatSet("t1", weekly, lamport: 5)], now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 570, bStart: 600, bEnd: 630), deferring: false)

    #expect(library.planSlots.count == 1)
    #expect(library.repeatRule(of: TaskID("t1")) == weekly)
    #expect(library.entries(of: TaskID("t1")).isEmpty)
  }

  @Test(
    "deferred, the second step has no block, and the task stays on the day with the first",
    .scenario("entries-and-steps", "Deferred"))
  func deferredStepHasNoBlock() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600), deferring: true)

    #expect(library.planSlots.map(\.start) == [540])
    #expect(library.planSlots.map(\.end) == [570])
    #expect(library.entries(of: TaskID("t1")).map(\.text) == ["Step 1", "Step 2"])
    #expect(library.tasks.map(\.id) == [TaskID("t1")])
  }

  @Test("an A that does not end after it starts changes nothing")
  func aBadAChangesNothing() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 540, bStart: 570, bEnd: 600), deferring: false)

    #expect(library.planSlots.count == 1)
    #expect(library.plan.entries.first?.minutes == 60)
  }
}

@Suite("When the times of a split are edited")
struct SplitEditorTests {
  private let times = SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600)

  private func editor(respecting: Bool, can: Bool = true) -> SplitEditor {
    SplitEditor(times: times, respectsEstimate: respecting, canRespectEstimate: can, limit: 1_440)
  }

  @Test("with the estimate respected, a new start for A leaves A's end and moves B's end the same way")
  func aStartMovesBEnd() {
    var split = editor(respecting: true)

    let taken = split.set(.aStart, to: 560)

    #expect(taken)
    #expect(split.times == SplitTimes(aStart: 560, aEnd: 570, bStart: 571, bEnd: 620))
  }

  @Test("with the estimate respected, a new end for A leaves A's start and moves B's start the same way")
  func aEndMovesBStart() {
    var split = editor(respecting: true)

    let taken = split.set(.aEnd, to: 580)

    #expect(taken)
    #expect(split.times == SplitTimes(aStart: 540, aEnd: 580, bStart: 581, bEnd: 600))
  }

  @Test("with the estimate respected, an edit of A that would leave B with no time is refused")
  func aEditThatEmptiesBIsRefused() {
    var split = editor(respecting: true)

    let refusedEnd = split.set(.aEnd, to: 600)
    let refusedStart = split.set(.aStart, to: 500)

    #expect(!refusedEnd)
    #expect(!refusedStart)
    #expect(split.times == times)
  }

  @Test("with the estimate respected, B keeps its length when its own times are edited")
  func bKeepsItsLength() {
    var split = editor(respecting: true)

    let movedEnd = split.set(.bEnd, to: 630)
    #expect(movedEnd)
    #expect(split.times.bStart == 601)
    #expect(split.times.bEnd == 630)

    let movedStart = split.set(.bStart, to: 610)
    #expect(movedStart)
    #expect(split.times.bEnd == 639)
    #expect(split.times.aStart == 540)
    #expect(split.times.aEnd == 570)
  }

  @Test("with the estimate respected, a move out of the day is refused")
  func moveOutOfTheDayIsRefused() {
    var split = editor(respecting: true)

    let refusedA = split.set(.bEnd, to: 1_450)
    #expect(!refusedA)
    let refusedB = split.set(.bStart, to: -10)
    #expect(!refusedB)
    #expect(split.times == times)
  }

  @Test("without it, an end moves alone, later than its start")
  func endMovesAlone() {
    var split = editor(respecting: false)

    let takenC = split.set(.aEnd, to: 580)
    #expect(takenC)
    #expect(split.times == SplitTimes(aStart: 540, aEnd: 580, bStart: 571, bEnd: 600))
  }

  @Test("without it, an end that would not be after its start is refused")
  func endNotAfterStartIsRefused() {
    var split = editor(respecting: false)

    let refusedC = split.set(.aEnd, to: 540)
    #expect(!refusedC)
    let refusedD = split.set(.bEnd, to: 500)
    #expect(!refusedD)
    #expect(split.times == times)
  }

  @Test("without it, a start that would not be before its end is refused, and an earlier one is taken")
  func startNotBeforeEndIsRefused() {
    var split = editor(respecting: false)

    let refusedE = split.set(.aStart, to: 570)
    #expect(!refusedE)
    let takenD = split.set(.aStart, to: 500)
    #expect(takenD)
    #expect(split.times.aStart == 500)
    #expect(split.times.aEnd == 570)
  }

  @Test("when the estimate cannot be respected it stays off")
  func cannotBeRespected() {
    var split = editor(respecting: false, can: false)

    split.setRespectsEstimate(true)

    #expect(!split.respectsEstimate)
  }

  @Test("the estimate can be switched on and off when it can be respected")
  func canBeSwitched() {
    var split = editor(respecting: true)

    split.setRespectsEstimate(false)
    #expect(!split.respectsEstimate)
    split.setRespectsEstimate(true)
    #expect(split.respectsEstimate)
  }
}

@MainActor
@Suite("When a split is undone")
struct SplitUndoTests {
  private let split = SplitTimes(aStart: 540, aEnd: 570, bStart: 600, bEnd: 630)

  @Test("one undo takes back a split: the steps, their blocks and the mode", .scenario("entries-and-steps", "One undo"))
  func oneUndoTakesBackASplit() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.splitTask(TaskID("t1"), times: split, deferring: false)
    library.undo()

    #expect(library.planSlots.count == 1)
    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.planSlots.first?.start == 540)
    #expect(library.planSlots.first?.end == 600)
    #expect(library.entries(of: TaskID("t1")).isEmpty)
    #expect(library.mode(of: TaskID("t1")) == .standalone)
  }

  @Test("redo after undoing a split splits again")
  func redoSplitsAgain() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.splitTask(TaskID("t1"), times: split, deferring: false)
    library.undo()
    library.redo()

    #expect(library.planSlots.map(\.start).sorted() == [540, 600])
    #expect(library.entries(of: TaskID("t1")).count == 2)
  }

  @Test("Set Times is one step to undo")
  func setTimesIsOneStep() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.setTimes(TaskID("t1"), start: 600, end: 630)
    library.undo()

    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.planSlots.first?.start == 540)
  }

  @Test("a part that starts out too short can be mended without touching the other")
  func shortPartCanBeMended() {
    var split = SplitEditor(
      times: SplitTimes(aStart: 540, aEnd: 540, bStart: 541, bEnd: 541), respectsEstimate: false,
      canRespectEstimate: true, limit: 1_440)

    let taken = split.set(.aEnd, to: 570)

    #expect(taken)
    #expect(split.times.aEnd == 570)
  }
}
