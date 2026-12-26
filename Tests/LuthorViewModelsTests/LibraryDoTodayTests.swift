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
  return library
}

private let inbox = [
  captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
  captured("t2", "pay tax", lamport: 3), estimated("t2", as: 30, lamport: 4),
]

@MainActor
@Suite("When Do Today plans a task")
struct DoTodayTimeViewModelTests {
  @Test("from a view other than Today, it takes the time now")
  func fromAnotherViewItTakesNow() {
    let library = makeLibrary(inbox, now: 600)
    library.show(.inbox)

    library.doToday([TaskID("t2")])
    library.show(.today)

    #expect(library.planSlots.first?.start == 600)
  }

  @Test("with another day shown, it takes the time now on today")
  func withAnotherDayShownItTakesNow() {
    let library = makeLibrary(inbox, now: 600)
    library.show(.today)
    library.showDay(monday.adding(days: 3))

    library.doToday([TaskID("t2")])
    library.showToday()

    #expect(library.planSlots.first?.start == 600)
  }

  @Test("when now is taken, it takes the next gap, and several go one after another")
  func whenNowIsTakenItTakesTheNextGap() {
    let library = makeLibrary(inbox, now: 600)
    library.show(.today)
    library.addToPlan(TaskID("t1"))
    library.show(.inbox)

    library.doToday([TaskID("t2")])
    library.show(.today)

    let starts = Dictionary(uniqueKeysWithValues: library.planSlots.map { ($0.entry.task.id.rawValue, $0.start) })
    #expect(starts["t1"] == 600)
    #expect(starts["t2"] == 660)
  }
}

@MainActor
@Suite("When a new task is scheduled for today on its card")
struct NewTaskScheduledTodayTests {
  private func save(_ library: LibraryViewModel, title: String, on day: CalendarDate) throws {
    library.beginNewItem(under: nil, kind: .task)
    library.setNewItemTitle(title)
    var card = try #require(library.newItem?.card)
    card.scheduled = day
    library.saveNewItem(card)
  }

  @Test("it takes the time now, not the start of the day")
  func itTakesTheTimeNow() throws {
    let library = makeLibrary(inbox, now: 1_080)

    try save(library, title: "call bank", on: monday)
    library.show(.today)

    #expect(library.planSlots.first { $0.entry.task.title == "call bank" }?.start == 1_080)
  }

  @Test("when now is taken, it takes the next gap")
  func itTakesTheNextGap() throws {
    let library = makeLibrary(inbox, now: 600)
    library.show(.today)
    library.addToPlan(TaskID("t1"))

    try save(library, title: "call bank", on: monday)

    #expect(library.planSlots.first { $0.entry.task.title == "call bank" }?.start == 660)
  }

  @Test("for another day it has no time of its own")
  func anotherDayHasNoStart() throws {
    let library = makeLibrary(inbox, now: 600)

    try save(library, title: "call bank", on: monday.adding(days: 2))
    library.show(.today)
    library.showDay(monday.adding(days: 2))

    #expect(library.planSlots.first?.start == library.plan.dayStart)
  }
}

@MainActor
@Suite("When the Do menu offers the coming days")
struct DoMenuViewModelTests {
  @Test(
    "the days are today and each of the next seven, whichever day Today shows",
    .scenario("calendar-view", "The days offered"), .scenario("calendar-view", "Counting from today"))
  func theDaysAreTodayAndTheNextSeven() {
    let library = makeLibrary(inbox, now: 600)
    library.show(.today)
    library.showDay(monday.adding(days: 3))

    #expect(library.doDays == (0...7).map { monday.adding(days: $0) })
    #expect(library.doDays.last == monday.adding(days: 7))
  }

  @Test(
    "doing a task on a later day plans it for that day, with no time of its own",
    .scenario("calendar-view", "Doing a task on a later day"))
  func doingATaskOnALaterDay() {
    let library = makeLibrary(inbox, now: 600)
    library.show(.inbox)

    library.doOn([TaskID("t2")], day: monday.adding(days: 2))

    #expect(library.scheduledDate(of: TaskID("t2")) == monday.adding(days: 2))
    library.show(.today)
    library.showDay(monday.adding(days: 2))
    #expect(library.planSlots.first?.start == library.plan.dayStart)
  }

  @Test("doing several tasks on a later day plans each of them", .scenario("calendar-view", "Several selected"))
  func doingSeveralTasksOnALaterDay() {
    let library = makeLibrary(inbox, now: 600)

    library.doOn([TaskID("t1"), TaskID("t2")], day: monday.adding(days: 7))

    #expect(library.scheduledDate(of: TaskID("t1")) == monday.adding(days: 7))
    #expect(library.scheduledDate(of: TaskID("t2")) == monday.adding(days: 7))
  }

  @Test("doing a task on today takes the time now, as Do Today did")
  func doingATaskOnTodayTakesTheTimeNow() {
    let library = makeLibrary(inbox, now: 600)

    library.doOn([TaskID("t2")], day: monday)
    library.show(.today)

    #expect(library.planSlots.first?.start == 600)
  }
}
