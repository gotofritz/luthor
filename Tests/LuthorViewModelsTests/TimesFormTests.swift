import LuthorViewModels
import Testing

/// A task from 09:00 to 10:00 on a day that is not today, so a split starts in halves.
private func form(keepsDuration: Bool = true, now: Int? = nil) -> TimesForm {
  TimesForm(start: 540, end: 600, keepsDuration: keepsDuration, now: now, limit: 1_440)
}

@Suite("When the times of a task are edited in one form")
struct TimesFormTests {
  @Test("it starts as a plain edit of start and end, with no split")
  func startsAsAPlainEdit() {
    let times = form()

    #expect(!times.splits)
    #expect(times.time(.aStart) == 540)
    #expect(times.time(.aEnd) == 600)
    #expect(times.isValid)
  }

  @Test("not split, keeping the original duration, a new start moves the end")
  func keepingTheDurationAStartMovesTheEnd() {
    var times = form()

    let taken = times.set(.aStart, to: 600)

    #expect(taken)
    #expect(times.time(.aStart) == 600)
    #expect(times.time(.aEnd) == 660)
  }

  @Test("not split, without keeping the duration, a time moves alone")
  func withoutKeepingTheDurationATimeMovesAlone() {
    var times = form(keepsDuration: false)

    let taken = times.set(.aEnd, to: 700)

    #expect(taken)
    #expect(times.time(.aStart) == 540)
    #expect(times.time(.aEnd) == 700)
  }

  @Test("not split, an end not after its start is refused")
  func anEndNotAfterItsStartIsRefused() {
    var times = form(keepsDuration: false)

    let taken = times.set(.aEnd, to: 540)

    #expect(!taken)
    #expect(times.time(.aEnd) == 600)
  }

  @Test("not split, the new task's times cannot be edited")
  func theNewTaskCannotBeEdited() {
    var times = form()

    let taken = times.set(.bStart, to: 700)

    #expect(!taken)
  }

  @Test("splitting proposes the new task as the second half of the time")
  func splittingProposesTheSecondHalf() {
    var times = form()

    times.setSplits(true)

    #expect(times.splits)
    #expect(times.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 571, bEnd: 600))
  }

  @Test("splitting a task under way ends the first part now")
  func splittingATaskUnderWay() {
    var times = form(now: 570)

    times.setSplits(true)

    #expect(times.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 570, bEnd: 600))
  }

  @Test("split, keeping the original duration, a new end for the first part moves the start of the new one")
  func splitKeepingTheDuration() {
    var times = form()
    times.setSplits(true)

    let taken = times.set(.aEnd, to: 580)

    #expect(taken)
    #expect(times.times == SplitTimes(aStart: 540, aEnd: 580, bStart: 581, bEnd: 600))
  }

  @Test("split, the new task's times can be edited")
  func splitTheNewTaskCanBeEdited() {
    var times = form(keepsDuration: false)
    times.setSplits(true)

    let taken = times.set(.bEnd, to: 640)

    #expect(taken)
    #expect(times.time(.bEnd) == 640)
  }

  @Test("the first part made before splitting is what is split")
  func theEditedTimesAreWhatIsSplit() {
    var times = form(keepsDuration: false)
    times.set(.aEnd, to: 660)

    times.setSplits(true)

    #expect(times.times == SplitTimes(aStart: 540, aEnd: 600, bStart: 601, bEnd: 660))
  }

  @Test("unticking split keeps the new task's times for when it is ticked again")
  func untickingKeepsTheNewTasksTimes() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.set(.bStart, to: 590)
    times.set(.bEnd, to: 640)

    times.setSplits(false)
    times.setSplits(true)

    #expect(times.time(.bStart) == 590)
    #expect(times.time(.bEnd) == 640)
  }

  @Test("a change to the plain times while not split is what is split next")
  func aChangeWhileNotSplitIsSplitNext() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.setSplits(false)

    times.set(.aStart, to: 500)
    times.setSplits(true)

    #expect(times.times == SplitTimes(aStart: 500, aEnd: 550, bStart: 551, bEnd: 600))
  }

  @Test("unticking the split puts the times of the task back as they were")
  func untickingPutsTheTimesBack() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.set(.aEnd, to: 560)

    times.setSplits(false)

    #expect(times.time(.aStart) == 540)
    #expect(times.time(.aEnd) == 600)
  }

  @Test("ticking the split again brings back the first part as it was edited too")
  func tickingAgainBringsBackTheFirstPart() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.set(.aEnd, to: 560)

    times.setSplits(false)
    times.setSplits(true)

    #expect(times.time(.aEnd) == 560)
  }

  @Test("split, a start far before the task moves the whole task there, as it does without a split")
  func splitAStartFarBeforeMovesTheWholeTask() {
    // A task at 14:00, and Now is 09:50: the first part cannot grow by four hours out of a one hour estimate.
    var times = TimesForm(start: 840, end: 900, keepsDuration: true, now: nil, limit: 1_440)
    times.setSplits(true)

    let taken = times.set(.aStart, to: 590)

    #expect(taken)
    #expect(times.times == SplitTimes(aStart: 590, aEnd: 620, bStart: 621, bEnd: 650))
  }

  @Test("split, moving the whole task out of the day is still refused")
  func splitMovingTheWholeTaskOutOfTheDayIsRefused() {
    var times = TimesForm(start: 840, end: 900, keepsDuration: true, now: nil, limit: 1_000)
    times.setSplits(true)

    let taken = times.set(.aStart, to: 1_100)

    #expect(!taken)
    #expect(times.times == SplitTimes(aStart: 840, aEnd: 870, bStart: 871, bEnd: 900))
  }

  @Test("split, the new task cannot start before the first part ends")
  func splitTheNewTaskCannotStartBeforeTheFirstEnds() {
    var times = form(keepsDuration: false)
    times.setSplits(true)

    let early = times.set(.bStart, to: 560)
    let late = times.set(.bStart, to: 590)

    #expect(!early)
    #expect(late)
    #expect(times.times == SplitTimes(aStart: 540, aEnd: 570, bStart: 590, bEnd: 600))
  }

  @Test("split, the first part cannot end after the new task starts")
  func splitTheFirstPartCannotEndAfterTheNewTaskStarts() {
    var times = form(keepsDuration: false)
    times.setSplits(true)

    let taken = times.set(.aEnd, to: 580)

    #expect(!taken)
    #expect(times.time(.aEnd) == 570)
  }

  @Test("split with the new task deferred, its times are not held to the first part")
  func deferredNewTaskIsNotHeldToTheFirstPart() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.deferred = true

    let taken = times.set(.aEnd, to: 580)

    #expect(taken)
  }

  @Test("an end picked before the start moves a task that keeps its duration back to end there")
  func anEndBeforeTheStartMovesTheTaskBack() {
    // A task at 14:00 and Now is 09:50: Now for the end puts the task at 08:50 to 09:50.
    var times = TimesForm(start: 840, end: 900, keepsDuration: true, now: nil, limit: 1_440)

    let taken = times.setClock(.aEnd, toMinuteOfDay: 590)

    #expect(taken)
    #expect(times.times.aStart == 530)
    #expect(times.times.aEnd == 590)
  }

  @Test("an end picked before the start is after midnight when the day reaches that far")
  func anEndBeforeTheStartIsAfterMidnight() {
    var times = TimesForm(start: 840, end: 900, keepsDuration: false, now: nil, limit: 1_700)

    let taken = times.setClock(.aEnd, toMinuteOfDay: 30)

    #expect(taken)
    #expect(times.times.aEnd == 1_470)
  }

  @Test("an end picked before the start is refused when the duration is not kept and the day ends at midnight")
  func anEndBeforeTheStartIsRefusedWithoutKeeping() {
    var times = TimesForm(start: 840, end: 900, keepsDuration: false, now: nil, limit: 1_440)

    let taken = times.setClock(.aEnd, toMinuteOfDay: 590)

    #expect(!taken)
    #expect(times.times.aEnd == 900)
  }

  @Test("a start picked is taken as it is")
  func aStartPickedIsTakenAsItIs() {
    var times = form(keepsDuration: false)

    let taken = times.setClock(.aStart, toMinuteOfDay: 500)

    #expect(taken)
    #expect(times.times.aStart == 500)
  }

  /// The day ends at 10:50 and it is 11:40, so the new task, which starts now, would be out of it.
  private func formWithNewTaskOutOfTheDay() -> TimesForm {
    TimesForm(start: 540, end: 600, keepsDuration: true, now: 700, limit: 650)
  }

  @Test("a split whose new task is out of the day is not valid")
  func aSplitOutOfTheDayIsNotValid() {
    var times = formWithNewTaskOutOfTheDay()
    #expect(times.isValid)

    times.setSplits(true)

    #expect(!times.isValid)
  }

  @Test("deferring the new task makes its times matter no more")
  func deferringIgnoresTheNewTasksTimes() {
    var times = formWithNewTaskOutOfTheDay()
    times.setSplits(true)

    times.deferred = true

    #expect(times.isValid)
  }

  @Test("unticking the split makes the new task's times matter no more")
  func unsplittingIgnoresTheNewTasksTimes() {
    var times = formWithNewTaskOutOfTheDay()
    times.setSplits(true)

    times.setSplits(false)

    #expect(times.isValid)
  }

  @Test("the duration cannot be kept when the first part has used the estimate up")
  func theDurationCannotBeKept() {
    var times = form(now: 700)

    times.setSplits(true)

    #expect(!times.canKeepDuration)
    #expect(!times.keepsDuration)
  }

  @Test("whether to keep the duration is shared by the plain edit and the split")
  func keepingTheDurationIsShared() {
    var times = form()
    times.setSplits(true)

    times.setKeepsDuration(false)
    times.setSplits(false)
    times.set(.aEnd, to: 700)

    #expect(times.time(.aStart) == 540)
    #expect(times.time(.aEnd) == 700)
  }
}
