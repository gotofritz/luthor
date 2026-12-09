import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeToday(_ events: [EventEnvelope] = []) -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(events)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { monday })
  library.reload()
  library.show(.today)
  return (library, log)
}

private let someTask = [captured("t1", "write report", lamport: 1)]

@MainActor
@Suite("When the plus button of the day's calendar is pressed")
struct AddTaskOnShownDayTests {
  @Test("a new task is being edited, planned for the day shown, and nothing is written yet")
  func aNewTaskIsPlannedForTheDayShown() {
    let (library, log) = makeToday(someTask)
    library.showNextDay()

    library.addTaskOnShownDay()

    #expect(library.newItem?.kind == .task)
    #expect(library.newItem?.parentID == nil)
    #expect(library.newItem?.card.scheduled == monday.adding(days: 1))
    #expect(log.events == someTask)
  }

  @Test("the task picked and the card being edited make way for the new one")
  func thePickedTaskMakesWay() {
    let (library, _) = makeToday(someTask)
    library.selection = TaskID("t1")

    library.addTaskOnShownDay()

    #expect(library.selection == nil)
    #expect(library.newItem != nil)
  }

  @Test("pressing it again starts a new task afresh, dropping the one begun")
  func pressingItAgainStartsAfresh() throws {
    let (library, _) = makeToday()
    library.addTaskOnShownDay()
    library.setNewItemTitle("half typed")
    let first = try #require(library.newItem?.number)

    library.addTaskOnShownDay()

    #expect(library.newItem?.card.title == "")
    #expect(try #require(library.newItem?.number) != first)
  }

  @Test("keeping it plans the task for that day, with no time")
  func keepingItPlansTheTaskForThatDay() throws {
    let (library, _) = makeToday()
    library.showNextDay()
    library.addTaskOnShownDay()
    let draft = try #require(library.newItem?.card)
    var card = draft
    card.title = "plan trip"

    library.saveNewItem(card)

    let created = try #require(library.tasks.first { $0.title == "plan trip" })
    #expect(library.scheduledDate(of: created.id) == monday.adding(days: 1))
    #expect(library.plannedStart(of: created.id) == nil)
    #expect(library.newItem == nil)
  }

  @Test("keeping it on today takes the time now or the next gap, like Do Today")
  func keepingItOnTodayTakesATime() throws {
    let (library, _) = makeToday()
    library.addTaskOnShownDay()
    var card = try #require(library.newItem?.card)
    card.title = "call bank"

    library.saveNewItem(card)

    let created = try #require(library.tasks.first { $0.title == "call bank" })
    #expect(library.scheduledDate(of: created.id) == monday)
    #expect(library.plannedStart(of: created.id) != nil)
  }
}

@MainActor
@Suite("When the plus button of the Calendar view is pressed")
struct AddTaskOnCalendarDayTests {
  @Test("a new task is being edited, planned for the day picked, and nothing is written yet")
  func aNewTaskIsPlannedForTheDayPicked() {
    let (library, log) = makeToday(someTask)
    library.show(.calendar)
    library.showCalendarDay(monday.adding(days: 3))

    library.addTaskOnCalendarDay()

    #expect(library.newItem?.kind == .task)
    #expect(library.newItem?.card.scheduled == monday.adding(days: 3))
    #expect(log.events == someTask)
  }

  @Test("with no day picked it starts nothing")
  func withNoDayPickedItStartsNothing() {
    let (library, _) = makeToday()
    library.show(.calendar)

    library.addTaskOnCalendarDay()

    #expect(library.newItem == nil)
  }

  @Test("keeping it lists the task on that day of the calendar")
  func keepingItListsTheTask() throws {
    let (library, _) = makeToday()
    library.show(.calendar)
    library.showCalendarDay(monday.adding(days: 3))
    library.addTaskOnCalendarDay()
    var card = try #require(library.newItem?.card)
    card.title = "renew passport"

    library.saveNewItem(card)

    #expect(library.calendarEntries.map(\.task.title) == ["renew passport"])
  }
}
