import LuthorViewModels
import Testing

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
