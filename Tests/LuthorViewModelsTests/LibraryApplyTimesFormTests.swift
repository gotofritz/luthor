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
@Suite("When the times form of a task is applied")
struct ApplyTimesFormTests {
  @Test("a plain edit sets the times of the task and makes no new task")
  func aPlainEditSetsTheTimes() throws {
    let library = makeLibrary(reportAtNine, now: 480)
    var form = try #require(library.timesForm(ofTask: TaskID("t1")))
    form.set(.aStart, to: 600)

    library.applyTimes(form, toTask: TaskID("t1"))

    #expect(library.planSlots.map(\.start) == [600])
    #expect(library.planSlots.map(\.end) == [660])
  }

  @Test("a split makes B a task of its own and shrinks A")
  func aSplitMakesANewTask() throws {
    let library = makeLibrary(reportAtNine, now: 480)
    var form = try #require(library.timesForm(ofTask: TaskID("t1")))
    form.setSplits(true)

    library.applyTimes(form, toTask: TaskID("t1"))

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.start) == [540, 571])
    #expect(slots.map(\.end) == [570, 600])
  }

  @Test("a split that was unticked again makes no new task")
  func anUntickedSplitMakesNoNewTask() throws {
    let library = makeLibrary(reportAtNine, now: 480)
    var form = try #require(library.timesForm(ofTask: TaskID("t1")))
    form.setSplits(true)
    form.setSplits(false)

    library.applyTimes(form, toTask: TaskID("t1"))

    #expect(library.planSlots.map(\.start) == [540])
    #expect(library.planSlots.map(\.end) == [600])
  }

  @Test("a split with the second step deferred leaves it with no block")
  func aDeferredSplitLeavesBWithNoBlock() throws {
    let library = makeLibrary(reportAtNine, now: 480)
    var form = try #require(library.timesForm(ofTask: TaskID("t1")))
    form.setSplits(true)
    form.deferred = true

    library.applyTimes(form, toTask: TaskID("t1"))

    #expect(library.planSlots.map(\.entry.task.id) == [TaskID("t1")])
    #expect(library.entries(of: TaskID("t1")).count == 2)
  }

  @Test("a task that is not on the calendar has no form")
  func noFormOffTheCalendar() {
    let library = makeLibrary(reportAtNine + [captured("t2", "elsewhere", lamport: 9)], now: 480)

    #expect(library.timesForm(ofTask: TaskID("t2")) == nil)
  }
}
