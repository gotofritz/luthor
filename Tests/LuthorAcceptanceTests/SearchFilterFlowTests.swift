import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given tasks and projects, when I search and filter the view I am in")
struct SearchFilterFlowTests {
  @Test(
    "a search narrows the projects view, nothing is written, and it is gone on another view and after a relaunch",
    .scenario("search-and-filter", "Not saved"))
  func aSearchNarrowsTheProjectsView() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    let taxes = try library.createProject("taxes", kind: .parallel)
    _ = try library.createProject("garden", kind: .parallel)
    library.capture("call bank")
    library.capture("file the return")
    library.file(try library.task("file the return"), into: taxes)
    library.show(.projects)
    let logBefore = try String(contentsOf: url, encoding: .utf8)

    library.filter.text = "RETURN"

    #expect(library.columns[0].entries.map(\.id) == ["project-\(taxes.rawValue)"])
    #expect(library.isFiltering)
    #expect(try String(contentsOf: url, encoding: .utf8) == logBefore)

    library.show(.inbox)
    #expect(!library.isFiltering)
    #expect(launchApp(on: url).filter.isEmpty)
  }

  @Test(
    "tags and priorities each take any of their choices, and together both have to match",
    .scenario("search-and-filter", "Both have to match"))
  func tagsAndPrioritiesCombine() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    library.capture("call dentist")
    library.capture("buy stamps")
    let bank = try library.task("call bank")
    let dentist = try library.task("call dentist")
    let stamps = try library.task("buy stamps")
    library.tagTask(bank, named: "calls")
    library.tagTask(dentist, named: "calls")
    library.tagTask(stamps, named: "errands")
    library.prioritize(bank, as: .critical)
    library.prioritize(stamps, as: .important)
    library.show(.inbox)
    let calls = try #require(library.tags.first { $0.name == "calls" }).id
    let errands = try #require(library.tags.first { $0.name == "errands" }).id

    library.toggleFilterTag(calls)
    library.toggleFilterTag(errands)
    #expect(library.tasks.map(\.title) == ["call bank", "call dentist", "buy stamps"])

    library.toggleFilterPriority(.critical)
    library.toggleFilterPriority(.important)
    #expect(library.tasks.map(\.title) == ["call bank", "buy stamps"])

    library.clearFilter()
    #expect(library.tasks.count == 3)
  }
}
