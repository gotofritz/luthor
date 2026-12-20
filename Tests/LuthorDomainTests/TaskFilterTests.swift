import LuthorDomain
import LuthorTestSupport
import Testing

private let events = [
  captured("t1", "call bank", lamport: 1),
  captured("t2", "pay tax", lamport: 1),
  captured("t3", "write report", lamport: 1),
  captured("t4", "plan trip", lamport: 1),
  captured("t5", "other context task", context: "work", lamport: 1),
  contextCreated("work", "Work", lamport: 0),
  projectCreated("p1", "taxes", lamport: 1),
  projectCreated("p2", "filing", under: "p1", lamport: 2),
  moved("t2", to: "p1", lamport: 3),
  moved("t3", to: "p2", lamport: 3),
  tagCreated("calls", "calls", lamport: 1),
  tagCreated("home", "home", lamport: 1),
  tagged("t1", with: "calls", lamport: 2),
  tagged("t1", with: "home", lamport: 3),
  tagged("t2", with: "calls", lamport: 2),
  prioritized("t1", as: .critical, lamport: 2),
  prioritized("t2", as: .critical, lamport: 2),
  prioritized("t3", as: .important, lamport: 2),
  dueSet("t2", on: "2026-10-20", lamport: 2),
  dueSet("t3", on: "2026-10-30", hard: false, lamport: 2),
]

private func titles(_ filter: TaskFilter) -> [String] {
  LibraryState.replay(events).tasks(in: .default, matching: filter, today: date("2026-10-19")).map(\.title)
}

@Suite("When a context's tasks are filtered")
struct TaskFilterTests {
  @Test(
    "no filter keeps every open task of the context, and nothing of another context",
    .scenario("search-and-filter", "No filter"))
  func noFilterKeepsEveryOpenTask() {
    #expect(titles(TaskFilter()) == ["call bank", "pay tax", "write report", "plan trip"])
    #expect(TaskFilter().isEmpty)
  }

  @Test("a tag keeps the tasks that carry it", .scenario("search-and-filter", "A tag"))
  func aTagKeepsTheTasksThatCarryIt() {
    #expect(titles(TaskFilter(tags: [TagID("calls")])) == ["call bank", "pay tax"])
  }

  @Test("several tags keep the tasks that carry any of them", .scenario("search-and-filter", "Several tags"))
  func severalTagsKeepTheTasksThatCarryAnyOfThem() {
    #expect(titles(TaskFilter(tags: [TagID("home"), TagID("calls")])) == ["call bank", "pay tax"])
    #expect(titles(TaskFilter(tags: [TagID("home")])) == ["call bank"])
  }

  @Test("a priority keeps the tasks that have it")
  func aPriorityKeepsTheTasksThatHaveIt() {
    #expect(titles(TaskFilter(priorities: [.critical])) == ["call bank", "pay tax"])
  }

  @Test(
    "several priorities keep the tasks that have any of them, no priority being one",
    .scenario("search-and-filter", "Priorities"))
  func severalPrioritiesKeepTheTasksThatHaveAnyOfThem() {
    #expect(titles(TaskFilter(priorities: [.important, .critical])) == ["call bank", "pay tax", "write report"])
    #expect(titles(TaskFilter(priorities: [nil])) == ["plan trip"])
    #expect(titles(TaskFilter(priorities: [nil, .important])) == ["write report", "plan trip"])
  }

  @Test(
    "a text keeps the tasks whose title or notes contain it, whatever the case", .scenario("search-and-filter", "Text"))
  func aTextKeepsTheTasksWhoseTitleOrNotesContainIt() {
    let noted = LibraryState.replay(events + [noted("t4", "Ask about the TAX office", lamport: 4)])

    let found = noted.tasks(in: .default, matching: TaskFilter(text: "tax"), today: date("2026-10-19"))

    #expect(found.map(\.title) == ["pay tax", "plan trip"])
  }

  @Test(
    "a text of only spaces keeps every task, and does not count as a filter",
    .scenario("search-and-filter", "Only spaces"))
  func aTextOfOnlySpacesKeepsEveryTask() {
    #expect(titles(TaskFilter(text: "  ")) == ["call bank", "pay tax", "write report", "plan trip"])
    #expect(TaskFilter(text: "  ").isEmpty)
  }

  @Test("a due range keeps the tasks due that way, counted from today", .scenario("search-and-filter", "A due range"))
  func aDueRangeKeepsTheTasksDueThatWay() {
    // Today is 2026-10-19; pay tax is due the 20th, write report the 30th.
    #expect(titles(TaskFilter(due: [.overdue])).isEmpty)
    #expect(titles(TaskFilter(due: [.today])).isEmpty)
    #expect(titles(TaskFilter(due: [.nextSevenDays])) == ["pay tax"])
    #expect(titles(TaskFilter(due: [.later])) == ["write report"])
    #expect(titles(TaskFilter(due: [.noDate])) == ["call bank", "plan trip"])
    #expect(titles(TaskFilter(due: [.noDate, .nextSevenDays])) == ["call bank", "pay tax", "plan trip"])
  }

  @Test("overdue and today are told apart from the days after", .scenario("search-and-filter", "Overdue and today"))
  func overdueAndTodayAreToldApart() {
    let state = LibraryState.replay(events)

    func found(_ range: DueRange, today: String) -> [String] {
      state.tasks(in: .default, matching: TaskFilter(due: [range]), today: date(today)).map(\.title)
    }

    #expect(found(.overdue, today: "2026-10-21") == ["pay tax"])
    #expect(found(.today, today: "2026-10-20") == ["pay tax"])
    #expect(found(.nextSevenDays, today: "2026-10-20").isEmpty)
    #expect(found(.later, today: "2026-10-20") == ["write report"])
    #expect(found(.nextSevenDays, today: "2026-10-23") == ["write report"])
  }

  @Test("a planned day keeps the tasks planned for it")
  func aPlannedDayKeepsTheTasksPlannedForIt() {
    let planned = LibraryState.replay(events + [scheduled("t4", on: "2026-10-22", lamport: 4)])

    let found = planned.tasks(
      in: .default, matching: TaskFilter(plannedOn: date("2026-10-22")), today: date("2026-10-19"))

    #expect(found.map(\.title) == ["plan trip"])
  }

  @Test("a project keeps its tasks and those of its sub-projects", .scenario("search-and-filter", "A project"))
  func aProjectKeepsItsTasksAndThoseOfItsSubprojects() {
    #expect(titles(TaskFilter(projectID: TaskID("p1"))) == ["pay tax", "write report"])
    #expect(titles(TaskFilter(projectID: TaskID("p2"))) == ["write report"])
  }

  @Test(
    "a deadline keeps the tasks due on that day or before, of either kind", .scenario("search-and-filter", "A deadline")
  )
  func aDeadlineKeepsTheTasksDueByThatDay() {
    #expect(titles(TaskFilter(dueBy: date("2026-10-20"))) == ["pay tax"])
    #expect(titles(TaskFilter(dueBy: date("2026-10-31"))) == ["pay tax", "write report"])
  }

  @Test(
    "a mode keeps the tasks in it, a task with a repeat rule being multiple", .scenario("search-and-filter", "A mode"))
  func aModeKeepsTheTasksInIt() {
    let moded = LibraryState.replay(
      events + [
        modeSet("t1", .multiple, lamport: 4),
        modeSet("t3", .multiple, lamport: 4),
        repeatSet("t4", RepeatRule(every: 1, unit: .week), lamport: 4),
      ])
    func found(_ modes: Set<TaskMode>) -> [String] {
      moded.tasks(in: .default, matching: TaskFilter(modes: modes), today: date("2026-10-19")).map(\.title)
    }

    #expect(found([.multiple]) == ["call bank", "write report", "plan trip"])
    #expect(found([.standalone]) == ["pay tax"])
    #expect(found([.multiple, .standalone]) == ["call bank", "pay tax", "write report", "plan trip"])
  }

  @Test("a mode is no filter on a project, which has none: it is listed when a task in it passes")
  func aModeSetsAProjectAside() {
    let moded = LibraryState.replay(events + [modeSet("t3", .multiple, lamport: 4)])
    let filter = TaskFilter(modes: [.multiple])
    let today = date("2026-10-19")

    #expect(moded.matchingItems(in: .default, matching: filter, today: today).map(\.title) == ["write report"])
    #expect(moded.isShown(TaskID("p1"), matching: filter, today: today))
    #expect(!moded.isShown(TaskID("p2"), matching: TaskFilter(modes: [.standalone]), today: today))
    #expect(!filter.isEmpty)
  }

  @Test("filters combine: a task has to pass every one")
  func filtersCombine() {
    let filter = TaskFilter(tags: [TagID("calls")], priorities: [.critical], projectID: TaskID("p1"))

    #expect(titles(filter) == ["pay tax"])
    #expect(!filter.isEmpty)
  }

  @Test("a filter that nothing passes keeps nothing", .scenario("search-and-filter", "Nothing passes"))
  func aFilterNothingPassesKeepsNothing() {
    #expect(titles(TaskFilter(tags: [TagID("home")], priorities: [.important])).isEmpty)
  }
}

@Suite("When Today's candidates are filtered")
struct CandidateFilterTests {
  private let state = LibraryState.replay(events)

  private func candidates(_ filter: TaskFilter) -> [String] {
    state.plan(for: .default, on: date("2026-10-19"), today: date("2026-10-19"), matching: filter)
      .candidates.map(\.task.title)
  }

  @Test("without a filter the plan is in the suggested order")
  func withoutAFilterThePlanIsAsItWas() {
    #expect(candidates(TaskFilter()) == ["pay tax", "write report", "call bank"])
  }

  @Test(
    "a tag keeps the candidates that carry it, in the suggested order",
    .scenario("search-and-filter", "The candidates narrow"))
  func aTagKeepsTheCandidatesThatCarryIt() {
    #expect(candidates(TaskFilter(tags: [TagID("calls")])) == ["pay tax", "call bank"])
  }

  @Test("a priority, a project and a deadline filter the candidates too")
  func aPriorityAProjectAndADeadlineFilterToo() {
    #expect(candidates(TaskFilter(priorities: [.important])) == ["write report"])
    #expect(candidates(TaskFilter(projectID: TaskID("p1"))) == ["pay tax", "write report"])
    #expect(candidates(TaskFilter(dueBy: date("2026-10-20"))) == ["pay tax"])
  }

  @Test(
    "the tasks planned for the day stay in the plan, whatever the filter",
    .scenario("search-and-filter", "The plan stays"))
  func thePlannedTasksStayInThePlan() {
    let planned = LibraryState.replay(events + [scheduled("t1", on: "2026-10-19", lamport: 4)])

    let plan = planned.plan(
      for: .default, on: date("2026-10-19"), today: date("2026-10-19"), matching: TaskFilter(tags: [TagID("ghost")]))

    #expect(plan.entries.map(\.task.title) == ["call bank"])
    #expect(plan.candidates.isEmpty)
  }
}

@Suite("When projects are filtered")
struct ProjectFilterTests {
  private let state = LibraryState.replay(
    events + [projectNoted("p2", "remember the receipts", lamport: 4)])
  private let today = date("2026-10-19")

  private func shows(_ project: String, _ filter: TaskFilter) -> Bool {
    state.isShown(TaskID(project), matching: filter, today: today)
  }

  @Test("with no filter every project is shown")
  func withNoFilterEveryProjectIsShown() {
    #expect(shows("p1", TaskFilter()))
    #expect(shows("p2", TaskFilter()))
  }

  @Test("a project is shown when its own title or notes match the text", .scenario("search-and-filter", "Its own text"))
  func aProjectIsShownWhenItsOwnTextMatches() {
    #expect(shows("p2", TaskFilter(text: "filing")))
    #expect(shows("p2", TaskFilter(text: "receipts")))
  }

  @Test(
    "a project is shown when a task in it, at any depth, passes", .scenario("search-and-filter", "A task in it passes"))
  func aProjectIsShownWhenATaskInItPasses() {
    // "write report" is in p2, which is in p1.
    #expect(shows("p1", TaskFilter(text: "report")))
    #expect(shows("p2", TaskFilter(text: "report")))
  }

  @Test(
    "a project is hidden when neither it nor anything in it passes",
    .scenario("search-and-filter", "A project nothing passes"))
  func aProjectIsHiddenWhenNothingPasses() {
    #expect(!shows("p1", TaskFilter(text: "holiday")))
    #expect(!shows("p2", TaskFilter(tags: [TagID("home")])))
  }

  @Test("a task passes the filter on its own, a project the filter calls for its tasks stays shown")
  func aTaskIsShownOnItsOwn() {
    #expect(state.isShown(TaskID("t1"), matching: TaskFilter(text: "bank"), today: today))
    #expect(!state.isShown(TaskID("t1"), matching: TaskFilter(text: "tax"), today: today))
  }
}

@Suite("When the items that match a filter are listed")
struct MatchingItemsTests {
  private let state = LibraryState.replay(
    events + [projectNoted("p2", "remember the receipts", lamport: 4)])

  private func found(_ filter: TaskFilter) -> [String] {
    state.matchingItems(in: .default, matching: filter, today: date("2026-10-19")).map(\.title)
  }

  @Test("tasks and projects that match on their own are listed, in the order they were captured")
  func tasksAndProjectsThatMatchOnTheirOwn() {
    #expect(found(TaskFilter(text: "tax")) == ["pay tax", "taxes"])
    #expect(found(TaskFilter(text: "receipts")) == ["filing"])
  }

  @Test("a project that only holds a match is not listed")
  func aProjectThatOnlyHoldsAMatchIsNotListed() {
    #expect(found(TaskFilter(text: "report")) == ["write report"])
  }

  @Test("nothing of another context, nothing completed")
  func nothingOfAnotherContextNothingCompleted() {
    let done = LibraryState.replay(events + [completed("t2", lamport: 5)])

    #expect(done.matchingItems(in: .default, matching: TaskFilter(text: "task"), today: date("2026-10-19")).isEmpty)
    #expect(
      done.matchingItems(in: .default, matching: TaskFilter(text: "tax"), today: date("2026-10-19")).map(\.title) == [
        "taxes"
      ])
  }

  @Test(
    "text written id: and the start of an ID keeps the open tasks whose ID starts so, whatever the case",
    .scenario("search-and-filter", "An ID prefix"))
  func anIDPrefixKeepsTheTasksWithThatID() {
    #expect(titles(TaskFilter(text: "id:t2")) == ["pay tax"])
    #expect(titles(TaskFilter(text: "  ID: T3 ")) == ["write report"])
    #expect(titles(TaskFilter(text: "id:t")) == ["call bank", "pay tax", "write report", "plan trip"])
    #expect(titles(TaskFilter(text: "id:zzz")).isEmpty)
  }

  @Test(
    "an ID not written with id: is just text, so an ordinary search is not polluted by IDs",
    .scenario("search-and-filter", "A bare ID"))
  func aBareIDIsNotMatched() {
    #expect(titles(TaskFilter(text: "t2")).isEmpty)
    #expect(titles(TaskFilter(text: "id:")).isEmpty)
  }

  @Test("an ID prefix still has to pass the other parts of the filter")
  func anIDPrefixCombinesWithTheRest() {
    #expect(titles(TaskFilter(text: "id:t", priorities: [.critical])) == ["call bank", "pay tax"])
  }
}

@Suite("When an item is looked up by the start of its ID")
struct IDLookupTests {
  private let state = LibraryState.replay(
    events + [completed("t4", lamport: 9), dropped("t1", lamport: 10)])

  @Test(
    "it finds open, completed and dropped tasks and projects, in any context",
    .scenario("search-and-filter", "Find by ID"))
  func itFindsEverything() {
    #expect(state.items(withIDPrefix: "t5").map(\.title) == ["other context task"])
    #expect(state.items(withIDPrefix: "t4").map(\.title) == ["plan trip"])
    #expect(state.items(withIDPrefix: "t1").map(\.title) == ["call bank"])
    #expect(state.items(withIDPrefix: "p").map(\.title) == ["taxes", "filing"])
  }

  @Test(
    "the case does not matter, and a blank or unknown prefix finds nothing",
    .scenario("search-and-filter", "An unknown prefix"))
  func caseAndBlanks() {
    #expect(state.items(withIDPrefix: "T2").map(\.title) == ["pay tax"])
    #expect(state.items(withIDPrefix: "  ").isEmpty)
    #expect(state.items(withIDPrefix: "nope").isEmpty)
  }
}
