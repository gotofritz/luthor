import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a library is exported and imported again")
struct LibraryExportTests {
  private let commands = Commands(deviceID: DeviceID("other"), ids: SequentialIDs())

  private func imported(_ events: [EventEnvelope], into log: [EventEnvelope] = []) throws -> LibraryState {
    let export = LibraryState.replay(events).export()
    return LibraryState.replay(log + (try commands.importLibrary(export, log: log)))
  }

  private let family: [EventEnvelope] = [
    projectCreated("p1", "Holiday", kind: .sequential, on: "2026-10-12", lamport: 1),
    captured("t1", "Book flights", under: "p1", lamport: 2),
    captured("t2", "Pack", under: "p1", lamport: 3),
    captured("t3", "Buy milk", lamport: 4),
    prioritized("t3", as: .critical, lamport: 5),
    estimated("t3", as: 15, lamport: 6),
    completed("t1", lamport: 7),
    projectCompleted("p1", lamport: 8),
  ]

  @Test(
    "the export is the same after a round trip through an empty library",
    .scenario("text-export-import", "A round trip"))
  func theExportSurvivesARoundTrip() throws {
    let before = LibraryState.replay(family).export()

    #expect(try imported(family).export() == before)
  }

  @Test(
    "a project turned back into a task once its tasks were done is still a task after a round trip",
    .scenario("text-export-import", "A demoted project"))
  func aDemotedProjectStaysATask() throws {
    let log = [
      projectCreated("p1", "Nutrition", lamport: 1), captured("t1", "Book the first visit", under: "p1", lamport: 2),
      completed("t1", lamport: 3), demoted("p1", lamport: 4),
    ]
    let before = LibraryState.replay(log).export()

    let after = try imported(log).export()

    #expect(before.firstDifference(from: after) == nil)
    #expect(after.items.first { $0.id == TaskID("p1") }?.kind == nil)
  }

  @Test(
    "an item finished on its own stays so, and one a project took along is listed with that project",
    .scenario("text-export-import", "Finished items"))
  func finishedItemsKeepTheirWay() {
    let items = LibraryState.replay(family).export().items

    #expect(items.map(\.id.rawValue) == ["p1", "t2", "t1", "t3"])
    #expect(items.map(\.status) == [.completed, .completed, .completed, .open])
    #expect(items.map { $0.finishedWith?.rawValue } == [nil, "p1", nil, nil])
  }

  @Test(
    "priority, estimate, kind and the day created are carried", .scenario("text-export-import", "Fields are carried"))
  func fieldsAreCarried() throws {
    let state = try imported(family)

    #expect(state.export().items.first { $0.id.rawValue == "t3" }?.priority == .critical)
    #expect(state.export().items.first { $0.id.rawValue == "t3" }?.estimate == 15)
    #expect(state.export().items.first { $0.id.rawValue == "p1" }?.kind == .sequential)
    #expect(state.export().items.first { $0.id.rawValue == "p1" }?.createdOn == date("2026-10-12"))
  }

  @Test(
    "the time of day of a due date is carried, so compacting the log does not lose it",
    .scenario("text-export-import", "A due time"))
  func aDueTimeIsCarried() throws {
    let events = family + [dueSet("t3", on: "2026-10-21", minute: 570, lamport: 9)]

    let state = try imported(events)

    #expect(state.dueDate(of: TaskID("t3")) == DueDate(date: date("2026-10-21"), isHard: true, minute: 570))
    #expect(state.export() == LibraryState.replay(events).export())
  }

  @Test(
    "a start date is carried, so compacting the log does not lose it", .scenario("text-export-import", "A start date"))
  func aStartDateIsCarried() throws {
    let events = family + [deferUntilSet("t3", on: "2026-10-21", lamport: 9)]

    let state = try imported(events)

    #expect(state.deferUntil(of: TaskID("t3")) == date("2026-10-21"))
    #expect(state.export() == LibraryState.replay(events).export())
  }

  @Test("settings and the weekly project review are carried", .scenario("text-export-import", "Settings and reviews"))
  func settingsAndReviewsAreCarried() throws {
    let events = [
      projectCreated("p1", "Holiday", lamport: 1),
      settingChanged(.themeAccent, to: "plum", context: "default", lamport: 2),
      settingChanged(.defaultEstimateMinutes, to: "20", lamport: 3),
      reviewDefaultSet(.every(days: 14), lamport: 4),
      reviewIntervalSet("p1", to: .every(days: 3), lamport: 5),
      projectReviewed("p1", on: "2026-10-19", lamport: 6),
      reviewDateSet("p1", to: "2026-10-30", lamport: 7),
    ]
    let before = LibraryState.replay(events)

    let after = try imported(events)

    #expect(after.export() == before.export())
    #expect(after.defaultReviewInterval == .every(days: 14))
    #expect(after.nextReviewDate(of: TaskID("p1")) == date("2026-10-30"))
  }

  @Test("importing what the library already has adds no events", .scenario("text-export-import", "Importing twice"))
  func importingTwiceAddsNothing() throws {
    let export = LibraryState.replay(family).export()

    #expect(try commands.importLibrary(export, log: family).isEmpty)
  }

  @Test("importing continues the Lamport counter of the log", .scenario("text-export-import", "The counter continues"))
  func importContinuesTheCounter() throws {
    let export = LibraryState.replay([captured("t9", "new", lamport: 1)]).export()
    let log = [captured("t1", "old", lamport: 40)]

    let events = try commands.importLibrary(export, log: log)

    #expect(events.map(\.lamport) == [41])
  }

  @Test(
    "an item in a context the export does not list is an error", .scenario("text-export-import", "An unknown context"))
  func anItemInAnUnknownContextIsAnError() {
    let export = LibraryExport(
      contexts: [], tags: [], items: [ExportedItem(id: TaskID("t1"), title: "x", context: ContextID("nowhere"))])

    #expect(throws: CommandError.noContext(ContextID("nowhere"))) { try commands.importLibrary(export, log: []) }
  }

  @Test("a renamed default context keeps its name", .scenario("text-export-import", "A renamed default context"))
  func aRenamedDefaultContextKeepsItsName() throws {
    let events = [contextRenamed("default", to: "Home", lamport: 1), captured("t1", "milk", lamport: 2)]

    let after = try imported(events)

    #expect(after.export().contexts.first?.name == "Home")
    #expect(after.export() == LibraryState.replay(events).export())
  }

  @Test(
    "a task finished in a context its project later left is exported without that parent",
    .scenario("text-export-import", "A task left behind"))
  func aFinishedTaskLeftBehindInAnotherContext() throws {
    let events = [
      contextCreated("work", "Work", lamport: 1),
      projectCreated("p1", "Holiday", lamport: 2),
      captured("t1", "Book flights", under: "p1", lamport: 3),
      completed("t1", lamport: 4),
      movedToContext("p1", toContext: "work", lamport: 5),
    ]

    let before = LibraryState.replay(events).export()

    #expect(before.items.first { $0.id.rawValue == "t1" }?.parent == nil)
    #expect(try imported(events).export() == before)
  }

  @Test("two libraries that differ say where", .scenario("text-export-import", "Differences are named"))
  func differencesAreNamed() {
    let one = LibraryState.replay([captured("t1", "milk", lamport: 1)]).export()
    let other = LibraryState.replay([captured("t1", "milk", lamport: 1), estimated("t1", as: 5, lamport: 2)]).export()
    let more = LibraryState.replay([captured("t1", "milk", lamport: 1), captured("t2", "eggs", lamport: 2)]).export()

    #expect(one.firstDifference(from: one) == nil)
    #expect(one.firstDifference(from: other) == "item t1 differs in estimate (was none, now 5)")
    #expect(one.firstDifference(from: more) == "1 items became 2")
  }

  @Test(
    "a difference names the item by the start of its ID and never shows what it says",
    .scenario("text-export-import", "No text in a difference"))
  func differencesHoldNoText() {
    let id = "7202e631-73d9-4042-8f75-beb7c80a01a0"
    let one = LibraryState.replay([captured(id, "Secret plan", lamport: 1)]).export()
    var other = one
    other.items[0].title = "Another secret"
    other.items[0].notes = "private words"
    other.items[0].kind = .parallel

    let message = one.firstDifference(from: other) ?? ""

    #expect(message.hasPrefix("item 7202e631 differs in "))
    #expect(message.contains("title") && message.contains("notes") && message.contains("kind (was none, now parallel)"))
    #expect(!message.contains("secret") && !message.contains("Secret") && !message.contains("private"))
    #expect(!message.contains(id))
  }

  @Test(
    "when several items differ, the first is named and the others are counted",
    .scenario("text-export-import", "Several differences"))
  func severalDifferencesAreCounted() {
    let events = [
      captured("t1", "milk", lamport: 1), captured("t2", "eggs", lamport: 2), captured("t3", "tea", lamport: 3),
    ]
    let one = LibraryState.replay(events).export()
    let other = LibraryState.replay(events + [estimated("t1", as: 5, lamport: 4), estimated("t3", as: 9, lamport: 5)])
      .export()

    #expect(
      one.firstDifference(from: other) == "item t1 differs in estimate (was none, now 5); 1 more item differs")
  }
}
