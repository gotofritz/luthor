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

/// "write report" (60m) starts at 09:00 on Monday.
private let reportAtNine = [
  captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
  scheduled("t1", on: "2026-10-19", lamport: 3), startSet("t1", 540, on: "2026-10-19", lamport: 4),
]

@MainActor
@Suite("When Respect the estimate is remembered")
struct RespectEstimateMemoryTests {
  @Test("it is on to start with, in the times form too")
  func onToStartWith() {
    let library = makeLibrary(reportAtNine, now: 480)

    #expect(library.respectsEstimate)
    #expect(library.timesForm(ofTask: TaskID("t1"))?.keepsDuration == true)
  }

  @Test("once unticked, the times form opens with it unticked")
  func untickedStaysUnticked() {
    let library = makeLibrary(reportAtNine, now: 480)

    library.setRespectsEstimate(false)

    #expect(library.timesForm(ofTask: TaskID("t1"))?.keepsDuration == false)
    #expect(library.timesForm(ofTask: TaskID("t1"))?.canKeepDuration == true)
  }

  @Test("ticking it again is remembered too")
  func tickedAgain() {
    let library = makeLibrary(reportAtNine, now: 480)
    library.setRespectsEstimate(false)

    library.setRespectsEstimate(true)

    #expect(library.timesForm(ofTask: TaskID("t1"))?.keepsDuration == true)
  }

  @Test("the app is told, to keep it for this Mac")
  func theAppIsTold() {
    let library = makeLibrary(reportAtNine, now: 480)
    var told: [Bool] = []
    library.onRespectsEstimateChanged = { told.append($0) }

    library.setRespectsEstimate(false)

    #expect(told == [false])
  }

  @Test("a value the app kept is the one it starts with")
  func keptValueIsTheStart() {
    let library = LibraryViewModel(
      log: InMemoryEventLog(reportAtNine), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { monday }, now: { 480 }, respectsEstimate: false)

    #expect(!library.respectsEstimate)
  }
}
