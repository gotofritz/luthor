import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("When a column of the browser is resized from its edge")
struct ColumnWidthsTests {
  @Test(
    "in the priorities view the priority column and the list keep separate widths",
    .scenario("list-views", "The priorities view"))
  func prioritiesViewColumnsAreSeparate() {
    let (library, _) = makeInbox()

    library.setColumnWidth(600, of: LibraryViewModel.prioritiesListID)

    #expect(LibraryViewModel.priorityPickerColumnID != LibraryViewModel.prioritiesListID)
    #expect(library.columnWidth(of: LibraryViewModel.priorityPickerColumnID, usually: 200) == 200)
  }

  @Test("a column has its usual width until it is resized", .scenario("list-views", "The usual width"))
  func usualWidth() {
    let (library, _) = makeInbox()

    #expect(library.columnWidth(of: "top", usually: 192) == 192)
  }

  @Test(
    "each column keeps the width it was dragged to, and no other changes",
    .scenario("list-views", "A width belongs to a column"))
  func widthBelongsToAColumn() {
    let (library, _) = makeInbox()

    library.setColumnWidth(260, of: "top")

    #expect(library.columnWidth(of: "top", usually: 192) == 260)
    #expect(library.columnWidth(of: "project-p1", usually: 440) == 440)
  }

  @Test("a width is held between a sliver and a screen", .scenario("list-views", "Clamped"))
  func widthIsClamped() {
    let (library, _) = makeInbox()

    library.setColumnWidth(2, of: "top")
    #expect(library.columnWidth(of: "top", usually: 192) == LibraryViewModel.columnWidthRange.lowerBound)

    library.setColumnWidth(5000, of: "top")
    #expect(library.columnWidth(of: "top", usually: 192) == LibraryViewModel.columnWidthRange.upperBound)
  }

  @Test("a column with a minimum cannot be dragged narrower than it", .scenario("list-views", "A minimum holds a drag"))
  func minimumHoldsADrag() {
    let (library, _) = makeInbox()

    library.setColumnWidth(150, of: "card", minimum: 300)

    #expect(library.columnWidth(of: "card", usually: 300, minimum: 300) == 300)
  }

  @Test(
    "a narrower width kept from before shows at the minimum, and a wider one is kept",
    .scenario("list-views", "A minimum holds a kept width"))
  func minimumHoldsAKeptWidth() {
    let (library, _) = makeInbox()
    library.setColumnWidth(150, of: "card")
    library.setColumnWidth(500, of: "wide")

    #expect(library.columnWidth(of: "card", usually: 300, minimum: 300) == 300)
    #expect(library.columnWidth(of: "wide", usually: 300, minimum: 300) == 500)
  }

  @Test("resetting a column gives it its usual width back", .scenario("list-views", "Resetting"))
  func resetting() {
    let (library, _) = makeInbox()
    library.setColumnWidth(260, of: "top")

    library.resetColumnWidth(of: "top")

    #expect(library.columnWidth(of: "top", usually: 192) == 192)
  }

  @Test(
    "each change is handed on to be kept, and widths kept before are the ones it starts with",
    .scenario("list-views", "Widths are kept"))
  func widthsAreKept() {
    let (library, _) = makeInbox()
    var kept: [String: Double] = [:]
    library.onColumnWidthsChanged = { kept = $0 }

    library.setColumnWidth(300, of: "project-p1")

    #expect(kept == ["project-p1": 300])
    let restored = LibraryViewModel(
      log: InMemoryEventLog([]), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-10-19") }, columnWidths: kept)
    #expect(restored.columnWidth(of: "project-p1", usually: 440) == 300)
  }

  @Test(
    "the widest title of a project's column is the longest of its tasks and sub-projects",
    .scenario("list-views", "The widest title of a project"))
  func widestTitleOfAColumn() {
    let (library, _) = makeInbox([
      projectCreated("p1", "Garden", lamport: 1),
      captured("t1", "mow", under: "p1", lamport: 2),
      projectCreated("p2", "Roses and other flowers", under: "p1", lamport: 3),
    ])
    library.open(.project(TaskID("p1")))

    #expect(library.widestTitle(inColumn: "project-p1") == "Roses and other flowers")
    #expect(library.widestTitle(inColumn: "top") == "Garden")
  }

  @Test(
    "the widest title of the inbox is the longest of its tasks",
    .scenario("list-views", "The widest title of the inbox"))
  func widestTitleOfTheInbox() {
    let (library, _) = makeInbox([captured("t1", "buy milk", lamport: 1), captured("t2", "call", lamport: 2)])

    #expect(library.widestTitle(inColumn: library.taskListID) == "buy milk")
  }

  @Test(
    "fitting a list adds the cells its rows show to the width of its title", .scenario("list-views", "The fitted width")
  )
  func fittedWidth() {
    let (library, _) = makeInbox()
    let withEverything = library.fittedWidth(forTitleWidth: 100, inList: library.taskListID)

    library.toggleColumn(.duration, inList: library.taskListID)

    #expect(withEverything - library.fittedWidth(forTitleWidth: 100, inList: library.taskListID) == 32)
    #expect(library.fittedWidth(forTitleWidth: 150, inList: library.taskListID) > withEverything - 32)
  }

  @Test("a very long title fits no wider than the most a fitted column takes", .scenario("list-views", "A maximum"))
  func fittedWidthHasAMaximum() {
    let (library, _) = makeInbox()

    #expect(library.fittedWidth(forTitleWidth: 5000, inList: library.taskListID) == LibraryViewModel.maxFittedWidth)
  }
}

@MainActor
@Suite("When a column has a width that fits its content")
struct ShrinkwrappedColumnTests {
  @Test("it is that width until the column is resized", .scenario("list-views", "Fitted until resized"))
  func fittedUntilResized() {
    let (library, _) = makeInbox()

    #expect(library.columnWidth(of: "top", usually: 192, fitted: 250) == 250)
    #expect(library.columnWidth(of: "top", usually: 192, fitted: nil) == 192)
  }

  @Test("a dragged width wins over the fitted one", .scenario("list-views", "Dragged wins"))
  func draggedWins() {
    let (library, _) = makeInbox()

    library.setColumnWidth(400, of: "top")

    #expect(library.columnWidth(of: "top", usually: 192, fitted: 250) == 400)
  }

  @Test("the fitted width is held between a sliver and a screen", .scenario("list-views", "A fitted width is clamped"))
  func fittedIsClamped() {
    let (library, _) = makeInbox()

    #expect(library.columnWidth(of: "top", usually: 192, fitted: 20) == LibraryViewModel.columnWidthRange.lowerBound)
    #expect(library.columnWidth(of: "top", usually: 192, fitted: 5000) == LibraryViewModel.columnWidthRange.upperBound)
  }

  @Test(
    "a double click toggles between the fitted width and the usual one",
    .scenario("list-views", "A double click toggles"))
  func doubleClickToggles() {
    let (library, _) = makeInbox()

    library.toggleColumnFit(of: "top", usually: 192, fitted: 250)
    #expect(library.columnWidth(of: "top", usually: 192, fitted: 250) == 192)

    library.toggleColumnFit(of: "top", usually: 192, fitted: 250)
    #expect(library.columnWidth(of: "top", usually: 192, fitted: 250) == 250)
  }

  @Test("a double click on a dragged column fits it", .scenario("list-views", "A double click on a dragged column"))
  func doubleClickFitsADraggedColumn() {
    let (library, _) = makeInbox()
    library.setColumnWidth(400, of: "top")

    library.toggleColumnFit(of: "top", usually: 192, fitted: 250)

    #expect(library.columnWidth(of: "top", usually: 192, fitted: 250) == 250)
  }

  @Test("with nothing to fit, a double click gives the usual width back", .scenario("list-views", "Nothing to fit"))
  func nothingToFit() {
    let (library, _) = makeInbox()
    library.setColumnWidth(400, of: "task-card")

    library.toggleColumnFit(of: "task-card", usually: 300, fitted: nil)

    #expect(library.columnWidth(of: "task-card", usually: 300, fitted: nil) == 300)
  }
}
