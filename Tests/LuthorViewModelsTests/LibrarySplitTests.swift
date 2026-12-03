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

@MainActor
@Suite("When a task is split in two")
struct SplitTaskTests {
  @Test("under way, A ends now and B takes the rest of the time from now, keeping the estimate")
  func underWayAEndsNow() {
    let library = makeLibrary(reportAtNine, now: 570)
    let editor = library.splitEditor(of: TaskID("t1"))

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600))
    #expect(editor?.respectsEstimate == true)
    #expect(editor?.canRespectEstimate == true)
  }

  @Test("not yet started, A is the first half and B the second, a minute after")
  func notYetStartedSplitsInHalf() {
    let library = makeLibrary(reportAtNine, now: 480)
    let editor = library.splitEditor(of: TaskID("t1"))

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600))
    #expect(editor?.respectsEstimate == true)
  }

  @Test("already over with the estimate used up, B is a minute from now and the estimate cannot be kept")
  func overWithTheEstimateUsedUp() {
    let library = makeLibrary(reportAtNine, now: 700)
    let editor = library.splitEditor(of: TaskID("t1"))

    #expect(editor?.times == SplitTimes(aStart: 540, aEnd: 600, bStart: 700, bEnd: 701))
    #expect(editor?.respectsEstimate == false)
    #expect(editor?.canRespectEstimate == false)
  }

  @Test("a day other than today splits in half, as a task not yet started does")
  func anotherDaySplitsInHalf() {
    let library = makeLibrary(reportAtNine, now: 700)
    library.showNextDay()
    library.schedule(TaskID("t1"), on: monday.adding(days: 1))
    library.setTimes(TaskID("t1"), start: 540, end: 600)

    #expect(
      library.splitEditor(of: TaskID("t1"))?.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600))
  }

  @Test("B becomes a session of the task and A shrinks to its times")
  func bBecomesASession() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 560, bStart: 600, bEnd: 630), deferring: false)

    #expect(library.plan.sessions.map(\.start) == [600])
    #expect(library.plan.sessions.map(\.minutes) == [30])
    #expect(library.planSlots.first?.start == 540)
    #expect(library.planSlots.first?.entry.minutes == 20)
    #expect(library.plan.entries.first?.minutes == 50)
  }

  @Test("deferred, B is a new task of its length among the candidates, and A shrinks")
  func deferredBGoesBackToTheCandidates() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600), deferring: true)

    #expect(library.plan.sessions.isEmpty)
    #expect(library.plan.entries.first?.minutes == 30)
    #expect(library.plan.candidates.map(\.task.title) == ["write report"])
    #expect(library.plan.candidates.map(\.minutes) == [30])
  }

  @Test("deferred, B of a repeating task does not repeat, so the split starts no second series")
  func deferredBDoesNotRepeat() {
    let weekly = RepeatRule(every: 1, unit: .week)
    let library = makeLibrary(reportAtNine + [repeatSet("t1", weekly, lamport: 5)], now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600), deferring: true)

    let copies = library.plan.candidates.map(\.task.id)
    #expect(copies.count == 1)
    #expect(library.repeatRule(of: TaskID("t1")) == weekly)
    #expect(copies.allSatisfy { library.repeatRule(of: $0) == nil })
  }

  @Test("an A that does not end after it starts changes nothing")
  func aBadAChangesNothing() {
    let library = makeLibrary(reportAtNine, now: 570)

    library.splitTask(
      TaskID("t1"), times: SplitTimes(aStart: 540, aEnd: 540, bStart: 570, bEnd: 600), deferring: false)

    #expect(library.plan.sessions.isEmpty)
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

  @Test("one undo takes back a split off a session")
  func oneUndoTakesBackASession() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.splitTask(TaskID("t1"), times: split, deferring: false)
    library.undo()

    #expect(library.plan.sessions.isEmpty)
    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.planSlots.first?.start == 540)
    #expect(library.planSlots.first?.end == 600)
  }

  @Test("one undo takes back a deferred split, copy included")
  func oneUndoTakesBackADeferredSplit() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.splitTask(TaskID("t1"), times: split, deferring: true)
    #expect(library.plan.candidates.count == 1)
    library.undo()

    #expect(library.plan.candidates.isEmpty)
    #expect(library.plan.entries.first?.minutes == 60)
    #expect(library.planSlots.first?.end == 600)
  }

  @Test("redo does the split again")
  func redoSplitsAgain() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.splitTask(TaskID("t1"), times: split, deferring: false)
    library.undo()
    library.redo()

    #expect(library.plan.sessions.map(\.start) == [600])
    #expect(library.planSlots.first?.entry.minutes == 30)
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

@Suite("When the times of a single task are edited")
struct TimesEditorTests {
  private func editor(respecting: Bool) -> TimesEditor {
    TimesEditor(start: 540, end: 545, respectsEstimate: respecting, limit: 1_440)
  }

  @Test("with the estimate respected, a new start moves the end to keep the duration")
  func startMovesEnd() {
    var times = editor(respecting: true)

    let taken = times.set(.start, to: 600)

    #expect(taken)
    #expect(times.start == 600)
    #expect(times.end == 605)
  }

  @Test("with the estimate respected, a new end moves the start to keep the duration")
  func endMovesStart() {
    var times = editor(respecting: true)

    let taken = times.set(.end, to: 700)

    #expect(taken)
    #expect(times.start == 695)
    #expect(times.end == 700)
  }

  @Test("with the estimate respected, a move out of the day is refused")
  func moveOutOfTheDayIsRefused() {
    var times = editor(respecting: true)

    let late = times.set(.start, to: 1_438)
    let early = times.set(.end, to: 3)

    #expect(!late)
    #expect(!early)
    #expect(times.start == 540)
    #expect(times.end == 545)
  }

  @Test("without it, a time moves alone")
  func timeMovesAlone() {
    var times = editor(respecting: false)

    let taken = times.set(.end, to: 600)

    #expect(taken)
    #expect(times.start == 540)
    #expect(times.end == 600)
  }

  @Test("without it, an end not after its start is refused, and so is a start not before its end")
  func endNotAfterStartIsRefused() {
    var times = editor(respecting: false)

    let end = times.set(.end, to: 540)
    let start = times.set(.start, to: 545)

    #expect(!end)
    #expect(!start)
    #expect(times.start == 540)
    #expect(times.end == 545)
  }

  @Test("switching the estimate on keeps the length the times have then")
  func switchingOnKeepsTheCurrentLength() {
    var times = editor(respecting: false)
    times.set(.end, to: 600)

    times.setRespectsEstimate(true)
    times.set(.start, to: 100)

    #expect(times.end == 160)
  }
}
