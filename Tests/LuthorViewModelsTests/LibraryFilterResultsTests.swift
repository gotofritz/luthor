import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("When the projects view is filtered, a results column lists the matches")
struct LibraryFilterResultsTests {
  @Test(
    "there is no results column until something is searched for",
    .scenario("search-and-filter", "No results column without a filter"))
  func noResultsColumnWithoutAFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)

    #expect(!library.showsFilterResults)
    #expect(library.filterResults.isEmpty)

    library.filter.text = "tax"
    #expect(library.showsFilterResults)
  }

  @Test(
    "it lists every task and project that matches, at any depth, and not a project that only holds one",
    .scenario("search-and-filter", "Listed"))
  func itListsEveryMatch() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)

    library.filter.text = "tax"
    #expect(library.filterResults.map(\.title) == ["buy stamps", "taxes", "pay tax"])

    library.filter.text = "fil"
    #expect(library.filterResults.map(\.title) == ["file form", "filing"])
  }

  @Test("the other views have none")
  func otherViewsHaveNone() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.priorities)

    library.filter.text = "tax"

    #expect(!library.showsFilterResults)
  }

  @Test(
    "a task picked in it opens its project path in the columns and selects it, keeping the filter",
    .scenario("search-and-filter", "A result is picked"))
  func pickingATaskOpensItsPath() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "form"

    library.showResult(TaskID("t5"))

    #expect(library.path == [TaskID("p1"), TaskID("p2")])
    #expect(library.selection == TaskID("t5"))
    #expect(library.filter.text == "form")
    #expect(library.showsFilterResults)
  }

  @Test("a task in no project is picked at the top level")
  func aLooseTaskIsPickedAtTheTopLevel() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "fil"
    library.showResult(TaskID("t5"))
    #expect(library.path == [TaskID("p1"), TaskID("p2")])

    library.filter = TaskFilter(tags: [TagID("calls")])
    library.showResult(TaskID("t1"))

    #expect(library.path.isEmpty)
    #expect(library.selection == TaskID("t1"))
  }

  @Test("a project picked in it opens that project, and nothing is selected")
  func aProjectPickedOpensIt() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "filing"

    library.showResult(TaskID("p2"))

    #expect(library.path == [TaskID("p1"), TaskID("p2")])
    #expect(library.selection == nil)
    #expect(library.filter.text == "filing")
  }

  @Test(
    "each result says where it is filed: its projects from the top, or nothing at the top level",
    .scenario("search-and-filter", "Where it is filed"))
  func eachResultSaysWhereItIsFiled() throws {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "fil"

    let form = try #require(library.filterResults.first { $0.id == TaskID("t5") })
    let filing = try #require(library.filterResults.first { $0.id == TaskID("p2") })

    #expect(library.location(of: form) == "taxes › filing")
    #expect(library.location(of: filing) == "taxes")
    #expect(library.location(of: TaskItem(id: TaskID("x"), title: "x", contextID: .default)) == nil)
  }
}

@MainActor
@Suite("When the calendar is filtered")
struct LibraryCalendarFilterTests {
  private let calendarEvents = [
    captured("t1", "call bank", lamport: 1), captured("t2", "pay tax", lamport: 1),
    scheduled("t1", on: "2026-10-21", lamport: 2), scheduled("t2", on: "2026-10-23", lamport: 2),
    dueSet("t2", on: "2026-10-25", lamport: 2),
  ]

  @Test("every day is listed until something is filtered")
  func everyDayIsListed() {
    let library = makeFilterLibrary(calendarEvents)

    library.show(.calendar)

    #expect(library.calendarDays.count == 426)
  }

  @Test(
    "only the days with a match are listed, counting the matches only", .scenario("search-and-filter", "The Calendar"))
  func onlyTheDaysWithAMatchAreListed() {
    let library = makeFilterLibrary(calendarEvents)
    library.show(.calendar)

    library.filter.text = "tax"

    #expect(library.calendarDays.map(\.date) == [date("2026-10-23"), date("2026-10-25")])
    #expect(library.calendarDays.map(\.plannedCount) == [1, 0])
    #expect(library.calendarDays.map(\.dueCount) == [0, 1])
  }

  @Test("clearing the filter lists every day again")
  func clearingListsEveryDayAgain() {
    let library = makeFilterLibrary(calendarEvents)
    library.show(.calendar)
    library.filter.text = "tax"

    library.clearFilter()

    #expect(library.calendarDays.count == 426)
  }
}
