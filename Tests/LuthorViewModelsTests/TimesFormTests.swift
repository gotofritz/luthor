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
    times.set(.aEnd, to: 580)

    times.setSplits(false)

    #expect(times.time(.aStart) == 540)
    #expect(times.time(.aEnd) == 600)
  }

  @Test("ticking the split again brings back the first part as it was edited too")
  func tickingAgainBringsBackTheFirstPart() {
    var times = form(keepsDuration: false)
    times.setSplits(true)
    times.set(.aEnd, to: 580)

    times.setSplits(false)
    times.setSplits(true)

    #expect(times.time(.aEnd) == 580)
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
