import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let today = date("2026-10-21")

@MainActor
private func makeLibrary(showDoneItems: Bool = true) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(day), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    context: .default, today: { today }, showDoneItems: showDoneItems)
  library.reload()
  library.show(.today)
  return library
}

/// "write report" was completed today, "lunch with David" has a ticked block today, and "call Ana" is open.
private let day = [
  captured("t1", "write report", lamport: 1), completed("t1", on: "2026-10-21", lamport: 2),
  captured("t2", "lunch with David", lamport: 3),
  entrySet("n1", task: "t2", "invite", done: true, on: "2026-10-21", at: 540, minutes: 30, lamport: 4),
  taskBlockSet("b1", task: "t2", 540, 570, on: "2026-10-21", entry: "n1", lamport: 5), blockTicked("b1", lamport: 6),
  captured("t3", "call Ana", lamport: 7),
]

@MainActor
@Suite("When the candidates list of Today shows done items")
struct DoneItemsListTests {
  @Test(
    "the Done section holds what was done on the day, and is on to begin with",
    .scenario("day-planning", "Completed that day"), .scenario("day-planning", "A ticked block"))
  func theSectionHoldsWhatWasDone() {
    let library = makeLibrary()

    #expect(library.showDoneItems)
    #expect(library.doneItems.map(\.task.id) == [TaskID("t1"), TaskID("t2")])
  }

  @Test("turning Show done items off hides the section, and on lists it again", .scenario("day-planning", "Hidden"))
  func hiddenAndShownAgain() {
    let library = makeLibrary()

    library.setShowDoneItems(false)
    #expect(library.doneItems.isEmpty)

    library.setShowDoneItems(true)
    #expect(library.doneItems.count == 2)
  }

  @Test(
    "the choice is reported for the app to keep, and a window starts with what it was kept at",
    .scenario("day-planning", "Kept"))
  func theChoiceIsKept() {
    let library = makeLibrary()
    var kept: Bool?
    library.onShowDoneItemsChanged = { kept = $0 }

    library.setShowDoneItems(false)

    #expect(kept == false)
    #expect(makeLibrary(showDoneItems: false).doneItems.isEmpty)
  }

  @Test("another day lists what was done on it", .scenario("day-planning", "Another day"))
  func anotherDay() {
    let library = makeLibrary()

    library.showDay(date("2026-10-22"))

    #expect(library.doneItems.isEmpty)
  }

  @Test("a block clicked on the grid asks the list to scroll to its task", .scenario("day-planning", "From the grid"))
  func fromTheGrid() {
    let library = makeLibrary()

    library.selection = TaskID("t3")

    #expect(library.listScroll?.taskID == TaskID("t3"))
  }

  @Test("a click in the list does not ask it to scroll", .scenario("day-planning", "From the list"))
  func fromTheList() {
    let library = makeLibrary()

    library.setSelection([TaskID("t3")])

    #expect(library.selection == TaskID("t3"))
    #expect(library.listScroll == nil)
  }
}
