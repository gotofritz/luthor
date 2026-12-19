import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

let filterMonday = date("2026-10-19")

@MainActor
func makeFilterLibrary(_ events: [EventEnvelope]) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { filterMonday })
  library.reload()
  return library
}

/// Three loose tasks, a project "taxes" with "pay tax" and a sub-project "filing" with "file form", and an
/// empty project "garden".
let filterEvents = [
  captured("t1", "call bank", lamport: 1), captured("t2", "buy stamps", lamport: 1),
  captured("t3", "plan trip", lamport: 1), projectCreated("p1", "taxes", lamport: 1),
  projectCreated("p2", "filing", under: "p1", lamport: 2), projectCreated("p3", "garden", lamport: 2),
  captured("t4", "pay tax", lamport: 2), moved("t4", to: "p1", lamport: 3),
  captured("t5", "file form", lamport: 2), moved("t5", to: "p2", lamport: 3),
  noted("t2", "for the tax office", lamport: 4),
  prioritized("t1", as: .critical, lamport: 2), prioritized("t2", as: .important, lamport: 2),
  tagCreated("calls", "calls", lamport: 1), tagged("t1", with: "calls", lamport: 2),
  tagged("t3", with: "calls", lamport: 2),
  scheduled("t1", on: "2026-10-21", lamport: 3), scheduled("t2", on: "2026-10-21", lamport: 3),
]

func columnTitles(_ entries: [ColumnEntry]) -> [String] {
  entries.map {
    switch $0 {
    case .project(let project): project.title
    case .task(let task): task.title
    }
  }
}

@MainActor
@Suite("When the window is filtered by text")
struct LibraryTextFilterTests {
  @Test("the inbox lists only the tasks whose title or notes contain it", .scenario("search-and-filter", "The Inbox"))
  func theInboxListsOnlyTheMatchingTasks() {
    let library = makeFilterLibrary(filterEvents + [captured("t6", "tax return", lamport: 5)])
    library.show(.inbox)
    #expect(library.tasks.map(\.title) == ["call bank", "buy stamps", "plan trip", "tax return"])

    library.filter.text = "RETURN"

    #expect(library.tasks.map(\.title) == ["tax return"])
  }

  @Test(
    "the top level of the projects keeps a project when a task deep inside it matches",
    .scenario("search-and-filter", "Projects"))
  func theTopLevelKeepsAProjectWithAMatchingTask() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)

    library.filter.text = "form"

    #expect(columnTitles(library.columns[0].entries) == ["taxes"])
  }

  @Test("a project's own column keeps its sub-projects and tasks that match, or hold a match")
  func aProjectColumnKeepsWhatMatches() {
    let library = makeFilterLibrary(filterEvents)
    library.open(.project(TaskID("p1")))
    #expect(columnTitles(library.columns[1].entries) == ["pay tax", "filing"])

    library.filter.text = "file"

    #expect(columnTitles(library.columns[1].entries) == ["filing"])
  }

  @Test("clearing the filter brings every item back", .scenario("search-and-filter", "Cleared"))
  func clearingTheFilterBringsEveryItemBack() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "zzz"
    #expect(library.columns[0].entries.isEmpty)

    library.clearFilter()

    #expect(library.filter.isEmpty)
    #expect(columnTitles(library.columns[0].entries) == ["taxes", "garden"])
  }
}

@MainActor
@Suite("When the lists of the window are filtered")
struct LibraryListFilterTests {
  @Test("the priorities list narrows to the tasks that pass")
  func thePrioritiesListNarrows() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.priorities)
    library.selectPriorities([.critical, .important])
    #expect(library.tasks.map(\.title) == ["call bank", "buy stamps"])

    library.filter.text = "stamps"

    #expect(library.tasks.map(\.title) == ["buy stamps"])
  }

  @Test("the tasks of a tag narrow to the tasks that pass")
  func theTasksOfATagNarrow() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.tags)
    library.showTag(TagID("calls"))

    library.filter.priorities = [nil]

    #expect(library.tasks.map(\.title) == ["plan trip"])
  }

  @Test("the tasks of the calendar day narrow to the tasks that pass")
  func theTasksOfTheCalendarDayNarrow() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.calendar)
    library.showCalendarDay(date("2026-10-21"))
    #expect(library.calendarEntries.map(\.task.title) == ["call bank", "buy stamps"])

    library.filter.tags = [TagID("calls")]

    #expect(library.calendarEntries.map(\.task.title) == ["call bank"])
    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("any of several tags and priorities passes, and the two kinds of filter both have to")
  func anyOfSeveralChoicesPasses() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.inbox)

    library.filter.priorities = [.critical, .important]
    #expect(library.tasks.map(\.title) == ["call bank", "buy stamps"])

    library.filter.tags = [TagID("calls")]
    #expect(library.tasks.map(\.title) == ["call bank"])
  }

  @Test("a due range narrows by today's date")
  func aDueRangeNarrowsByToday() {
    let library = makeFilterLibrary(filterEvents + [dueSet("t3", on: "2026-10-20", lamport: 5)])
    library.show(.inbox)

    library.toggleFilterDue(.nextSevenDays)

    #expect(library.tasks.map(\.title) == ["plan trip"])
  }
}

@MainActor
@Suite("When the filter is changed from the bar")
struct LibraryFilterBarTests {
  @Test(
    "toggling a tag, a priority or a due range sets it, and toggling again drops it",
    .scenario("search-and-filter", "Toggling"))
  func togglingSetsAndDrops() {
    let library = makeFilterLibrary(filterEvents)

    library.toggleFilterTag(TagID("calls"))
    library.toggleFilterPriority(.critical)
    library.toggleFilterPriority(nil)
    library.toggleFilterDue(.overdue)
    #expect(library.filter.tags == [TagID("calls")])
    #expect(library.filter.priorities == [.critical, nil])
    #expect(library.filter.due == [.overdue])

    library.toggleFilterTag(TagID("calls"))
    library.toggleFilterPriority(.critical)
    library.toggleFilterPriority(nil)
    library.toggleFilterDue(.overdue)
    #expect(library.filter.isEmpty)
  }

  @Test("the filter is on once something is set, and blank text does not set it")
  func theFilterIsOnOnceSomethingIsSet() {
    let library = makeFilterLibrary(filterEvents)
    #expect(!library.isFiltering)

    library.filter.text = "  "
    #expect(!library.isFiltering)

    library.filter.text = "tax"
    #expect(library.isFiltering)
  }

  @Test("chips are for what the box does not show: the search text alone has none")
  func theSearchTextAloneHasNoChips() {
    let library = makeFilterLibrary(filterEvents)

    library.filter.text = "tax"
    #expect(!library.hasFilterChips)

    library.toggleFilterPriority(.critical)
    #expect(library.hasFilterChips)

    library.toggleFilterPriority(.critical)
    #expect(!library.hasFilterChips)
  }

  @Test("a tag deleted leaves the filter", .scenario("search-and-filter", "A deleted tag"))
  func aDeletedTagLeavesTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.toggleFilterTag(TagID("calls"))

    library.removeTag(TagID("calls"))

    #expect(library.filter.tags.isEmpty)
  }

  @Test("only the views that list tasks can be filtered")
  func onlySomeViewsCanBeFiltered() {
    let library = makeFilterLibrary(filterEvents)

    let filterable = NavigationSection.allCases.filter { section in
      library.show(section)
      return library.canFilter
    }

    #expect(
      Set(filterable) == [.inbox, .projects, .priorities, .today, .calendar, .tags])
  }
}

@MainActor
@Suite("When the window moves to another view")
struct LibraryFilterResetTests {
  @Test("going to another view of the rail drops the filter", .scenario("search-and-filter", "Another view"))
  func goingToAnotherViewDropsTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.tags)
    library.filter.text = "tax"

    library.show(.inbox)

    #expect(library.filter.isEmpty)
  }

  @Test("choosing the view that is already shown keeps the filter")
  func choosingTheShownViewKeepsTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.inbox)
    library.filter.text = "tax"

    library.show(.inbox)

    #expect(library.filter.text == "tax")
  }

  @Test("opening a project in the projects keeps the filter, going there from another view drops it")
  func openingAProjectKeepsTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "tax"

    library.open(.project(TaskID("p1")))
    #expect(library.filter.text == "tax")

    library.show(.priorities)
    library.filter.text = "tax"
    library.showInProjects(TaskID("t4"))
    #expect(library.filter.isEmpty)
  }

  @Test("opening the inbox from the projects drops the filter")
  func openingTheInboxDropsTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.projects)
    library.filter.text = "tax"

    library.open(.inbox)

    #expect(library.filter.isEmpty)
  }

  @Test("picking another day of the calendar keeps the filter")
  func pickingAnotherDayKeepsTheFilter() {
    let library = makeFilterLibrary(filterEvents)
    library.show(.calendar)
    library.filter.text = "tax"

    library.showCalendarDay(date("2026-10-21"))

    #expect(library.filter.text == "tax")
  }
}
