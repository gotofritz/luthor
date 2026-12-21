import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")

/// A log built by commands, so every fact a command can write is set.
private struct Library {
  let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
  var log: [EventEnvelope] = []

  /// Runs a command on the log and keeps what it wrote.
  @discardableResult
  mutating func run(_ command: (Commands, [EventEnvelope]) throws -> [EventEnvelope]) -> [EventEnvelope] {
    guard let events = try? command(commands, log) else {
      Issue.record("a command of the fixture failed")
      return []
    }
    log += events
    return events
  }

  /// A task captured into the default context, or into `project`.
  mutating func task(_ title: String, in project: TaskID? = nil) -> TaskID {
    let events = run { commands, log in
      if let project { return try commands.capture(title: title, into: project, today: monday, log: log) }
      return try commands.capture(title: title, in: .default, today: monday, log: log)
    }
    for event in events {
      if case .taskCaptured(let captured) = event.payload { return captured.taskID }
    }
    Issue.record("no task was captured")
    return TaskID("missing")
  }

  mutating func project(_ title: String, under parent: TaskID? = nil) -> TaskID {
    let events = run { commands, log in
      if let parent {
        return try commands.createProject(title: title, kind: .parallel, under: parent, today: monday, log: log)
      }
      return try commands.createProject(title: title, kind: .parallel, in: .default, today: monday, log: log)
    }
    for event in events {
      if case .taskCaptured(let captured) = event.payload { return captured.taskID }
    }
    Issue.record("no project was created")
    return TaskID("missing")
  }

  mutating func block(_ title: String) -> BlockID {
    let events = run {
      try $0.addBlock(title: title, hours: DayHours(start: 720, end: 780), for: .default, on: monday, log: $1)
    }
    for event in events {
      if case .blockSet(let set) = event.payload { return set.blockID }
    }
    Issue.record("no block was added")
    return BlockID("missing")
  }

  mutating func tag(_ name: String) -> TagID {
    let events = run { try $0.createTag(named: name, in: .default, log: $1) }
    for event in events {
      if case .tagCreated(let created) = event.payload { return created.tagID }
    }
    Issue.record("no tag was created")
    return TagID("missing")
  }
}

/// A library with every fact set: start times, delegations, due dates, tags, notes, repeats, ad hoc tasks, orders,
/// blocks, a finished task, project and a dropped task.
private struct Fixture {
  var library = Library()
  let planned: TaskID
  let waiting: TaskID
  let loose: TaskID
  let filed: TaskID
  let second: TaskID
  let finished: TaskID
  let dropped: TaskID
  let repeating: TaskID
  let project: TaskID
  let doneProject: TaskID
  let emptyProject: TaskID
  let reviewedProject: TaskID
  let block: BlockID
  let tag: TagID
  let spareTag: TagID
  let otherContext: ContextID

  init() {
    var lib = Library()
    project = lib.project("trip")
    filed = lib.task("book flights", in: project)
    second = lib.task("book hotel", in: project)
    planned = lib.task("write report")
    waiting = lib.task("get quote")
    loose = lib.task("tidy desk")
    finished = lib.task("send invoice")
    dropped = lib.task("old idea")
    repeating = lib.task("water plants")
    doneProject = lib.project("taxes")
    emptyProject = lib.project("someday ideas")
    reviewedProject = lib.project("garden")
    block = lib.block("lunch")
    tag = lib.tag("work")
    spareTag = lib.tag("home")
    var made: ContextID?
    for event in lib.run({ try $0.createContext(name: "other", log: $1) }) {
      if case .contextCreated(let created) = event.payload { made = created.contextID }
    }
    otherContext = made ?? .default

    lib.run { try $0.prioritize(taskID: planned, as: .critical, log: $1) }
    lib.run { try $0.estimate(taskID: planned, as: 45, log: $1) }
    lib.run { try $0.setDue(taskID: planned, to: tuesday, isHard: true, log: $1) }
    lib.run { try $0.setDueTime(taskID: planned, to: 540, log: $1) }
    lib.run { try $0.schedule(taskID: planned, on: monday, log: $1) }
    lib.run { try $0.setStart(taskID: planned, on: monday, minute: 600, log: $1) }
    lib.run { try $0.setNotes(taskID: planned, to: "first\nsecond", log: $1) }
    lib.run { try $0.tag(taskID: planned, with: tag, log: $1) }
    lib.run { try $0.schedule(taskID: filed, on: monday, log: $1) }
    lib.run { try $0.orderPlan(of: .default, on: monday, as: [filed, planned], log: $1) }
    lib.run { try $0.schedule(taskID: waiting, on: monday, log: $1) }
    lib.run { try $0.delegate(taskID: waiting, to: "Sam", since: monday, followUp: tuesday, log: $1) }
    lib.run { try $0.setMode(taskID: loose, to: .multiple, log: $1) }
    lib.run { try $0.setRepeat(taskID: repeating, to: RepeatRule(every: 1, unit: .week), dueIfNone: monday, log: $1) }
    lib.run { try $0.schedule(taskID: finished, on: monday, log: $1) }
    lib.run { try $0.setStart(taskID: finished, on: monday, minute: 540, log: $1) }
    lib.run { try $0.complete(taskID: finished, today: monday, log: $1) }
    lib.run { try $0.schedule(taskID: dropped, on: monday, log: $1) }
    lib.run { try $0.drop(taskID: dropped, log: $1) }
    lib.run { try $0.completeProject(doneProject, today: monday, log: $1) }
    lib.run { try $0.setReviewInterval(of: project, to: .every(days: 14), log: $1) }
    lib.run { try $0.reviewProject(reviewedProject, on: monday, log: $1) }
    lib.run { try $0.setNextReview(of: reviewedProject, to: date("2026-11-02"), log: $1) }
    library = lib
  }
}

private struct Case {
  let name: String
  /// The facts that undo leaves behind on purpose, and why is said where the case is listed.
  let leaves: [String]
  let change: (Fixture, Commands, [EventEnvelope]) throws -> [EventEnvelope]

  init(
    _ name: String,
    leaves: [String] = [],
    _ change: @escaping (Fixture, Commands, [EventEnvelope]) throws -> [EventEnvelope]
  ) {
    self.name = name
    self.leaves = leaves
    self.change = change
  }
}

/// Every command of `Commands` the app records for Undo, run on a library with every fact set.
private func undoableCases() -> [Case] {
  [
    Case("rename") { try $1.rename(taskID: $0.planned, to: "write the report", log: $2) },
    Case("prioritize") { try $1.prioritize(taskID: $0.planned, as: .someday, log: $2) },
    Case("estimate") { try $1.estimate(taskID: $0.planned, as: 90, log: $2) },
    Case("set due") { try $1.setDue(taskID: $0.planned, to: nil, isHard: false, log: $2) },
    Case("set due time") { try $1.setDueTime(taskID: $0.planned, to: 600, log: $2) },
    Case("clear due time") { try $1.setDueTime(taskID: $0.planned, to: nil, log: $2) },
    Case("schedule another day") { try $1.schedule(taskID: $0.planned, on: tuesday, log: $2) },
    Case("unschedule") { try $1.unschedule(taskID: $0.planned, log: $2) },
    Case("set start") { try $1.setStart(taskID: $0.planned, on: monday, minute: 660, log: $2) },
    Case("clear start") { try $1.setStart(taskID: $0.planned, on: monday, minute: nil, log: $2) },
    Case("delegate") { try $1.delegate(taskID: $0.planned, to: "Kim", since: monday, followUp: nil, log: $2) },
    Case("redelegate") { try $1.delegate(taskID: $0.waiting, to: "Kim", since: tuesday, followUp: nil, log: $2) },
    Case("reclaim") { try $1.reclaim(taskID: $0.waiting, on: tuesday, log: $2) },
    Case("drop") { try $1.drop(taskID: $0.planned, log: $2) },
    Case("drop a delegated task") { try $1.drop(taskID: $0.waiting, log: $2) },
    Case("send to someday") { try $1.sendToSomeday(taskID: $0.planned, log: $2) },
    Case("complete") { try $1.complete(taskID: $0.planned, today: monday, log: $2) },
    Case("complete a delegated task") { try $1.complete(taskID: $0.waiting, today: monday, log: $2) },
    // A task done again is the latest in the completed list.
    Case("reopen a completed task", leaves: ["finishedOrder (order)"]) { try $1.reopen(taskID: $0.finished, log: $2) },
    Case("reopen a dropped task", leaves: ["finishedOrder (order)"]) { try $1.reopen(taskID: $0.dropped, log: $2) },
    Case("move to a project") { try $1.move(taskID: $0.planned, to: $0.project, log: $2) },
    Case("move out of a project") { try $1.move(taskID: $0.filed, to: nil, log: $2) },
    Case("move a child up") { try $1.moveChild($0.second, by: -1, log: $2) },
    Case("set notes") { try $1.setNotes(taskID: $0.planned, to: "other", log: $2) },
    Case("append a note") { try $1.appendNote(taskID: $0.planned, "third", log: $2) },
    Case("delete a note") { try $1.deleteNote(taskID: $0.planned, at: 0, log: $2) },
    Case("edit a note") { try $1.editNote(taskID: $0.planned, at: 0, to: "changed", log: $2) },
    Case("rename a project") { try $1.renameProject($0.project, to: "holiday", log: $2) },
    Case("set a project's kind") { try $1.setKind(of: $0.project, to: .sequential, log: $2) },
    Case("set a project's notes") { try $1.setNotes(ofProject: $0.project, to: "plan", log: $2) },
  ] + tagAndProjectCases() + planAndReviewCases() + completedTaskCases()
}

private func tagAndProjectCases() -> [Case] {
  [
    Case("tag") { try $1.tag(taskID: $0.planned, with: $0.spareTag, log: $2) },
    Case("untag") { try $1.untag(taskID: $0.planned, from: $0.tag, log: $2) },
    // The tag made for the tagging stays: it changes nothing a user sees until used.
    Case("tag by name", leaves: ["tagItems"]) { try $1.tag(taskID: $0.loose, named: "errands", log: $2) },
    Case("set tags", leaves: ["tagItems"]) { try $1.setTags(taskID: $0.planned, to: ["home", "new"], log: $2) },
    // A tag deleted comes back last in its list.
    Case("delete a tag", leaves: ["tagItems (order)"]) { try $1.deleteTag($0.tag, log: $2) },
    Case("set a repeat") {
      try $1.setRepeat(taskID: $0.planned, to: RepeatRule(every: 2, unit: .day), dueIfNone: monday, log: $2)
    },
    Case("stop a repeat") { try $1.setRepeat(taskID: $0.repeating, to: nil, dueIfNone: nil, log: $2) },
    Case("make a series") { try $1.setMode(taskID: $0.planned, to: .multiple, log: $2) },
    Case("make ordinary") { try $1.setMode(taskID: $0.loose, to: .standalone, log: $2) },
    Case("make ordinary a task that repeats") { try $1.setMode(taskID: $0.repeating, to: .standalone, log: $2) },
    Case("finish an occurrence of a series") { try $1.complete(taskID: $0.repeating, today: monday, log: $2) },
    Case("skip an occurrence of a series") { try $1.skip(taskID: $0.repeating, today: monday, log: $2) },
    Case("add a block") {
      try $1.addBlock(title: "gym", hours: DayHours(start: 900, end: 960), for: .default, on: monday, log: $2)
    },
    Case("update a block") { try $1.updateBlock($0.block, title: "late lunch", start: 780, end: 840, log: $2) },
    Case("remove a block") { try $1.removeBlock($0.block, log: $2) },
    Case("add a block of a task") {
      try $1.addBlock(forTask: $0.repeating, on: tuesday, start: 900, end: 960, log: $2)
    },
    Case("move a block of a task") {
      let block = try #require(LibraryState.replay($2).blocks(of: $0.planned, on: monday).first)
      return try $1.updateBlock(block.id, title: "", start: 840, end: 900, log: $2)
    },
    Case("tick a block of a task") {
      let block = try #require(LibraryState.replay($2).blocks(of: $0.planned, on: monday).first)
      return try $1.tickBlock(block.id, isDone: true, log: $2)
    },
    Case("remove a block of a task") {
      let block = try #require(LibraryState.replay($2).blocks(of: $0.planned, on: monday).first)
      return try $1.removeBlock(block.id, log: $2)
    },
    Case("take a task off its day with its blocks") { try $1.removeFromDay(taskID: $0.planned, on: monday, log: $2) },
    Case("plan a task for another day with blocks on its day") {
      try $1.schedule(taskID: $0.planned, on: tuesday, log: $2)
    },
    Case("complete a project") { try $1.completeProject($0.project, today: monday, log: $2) },
    Case("drop a project") { try $1.dropProject($0.project, log: $2) },
    Case("reopen a project") { try $1.reopenProject($0.doneProject, log: $2) },
    Case("promote a task to a project") { try $1.promote(taskID: $0.loose, log: $2) },
    Case("demote a project to a task") { try $1.demote(projectID: $0.emptyProject, log: $2) },
    // A task captured is taken back by deleting it, which keeps its place in the capture order.
    Case("capture a task", leaves: ["captureOrder"]) {
      try $1.capture(title: "new !a 15m", in: .default, today: monday, log: $2)
    },
  ]
}

private func completedTaskCases() -> [Case] {
  [
    Case("add a block to a completed standalone task", leaves: ["finishedOrder (order)"]) {
      let block = try #require(LibraryState.replay($2).blocks(of: $0.finished).first)
      return try $1.addBlockToCompleted(
        taskID: $0.finished, doneBlock: block.block.id, on: tuesday, hours: DayHours(start: 900, end: 960), log: $2)
    }
  ]
}

private func planAndReviewCases() -> [Case] {
  [
    Case("order the plan") { try $1.orderPlan(of: .default, on: monday, as: [$0.planned, $0.filed], log: $2) },
    Case("order a day that had no order") {
      try $1.orderPlan(of: .default, on: tuesday, as: [$0.planned, $0.filed], log: $2)
    },
    Case("move to another context") { try $1.move(taskID: $0.planned, toContext: $0.otherContext, log: $2) },
    Case("move a delegated task to another context") {
      try $1.move(taskID: $0.waiting, toContext: $0.otherContext, log: $2)
    },
    Case("move a task of a project to another context") {
      try $1.move(taskID: $0.filed, toContext: $0.otherContext, log: $2)
    },
    Case("move a project to another context") {
      try $1.move(projectID: $0.project, toContext: $0.otherContext, log: $2)
    },
    Case("set a project's review interval") { try $1.setReviewInterval(of: $0.project, to: .off, log: $2) },
    Case("clear a project's review interval") { try $1.setReviewInterval(of: $0.project, to: nil, log: $2) },
    Case("give a project a review interval") {
      try $1.setReviewInterval(of: $0.emptyProject, to: .every(days: 3), log: $2)
    },
    Case("choose the next review") { try $1.setNextReview(of: $0.project, to: tuesday, log: $2) },
    Case("choose another next review") {
      try $1.setNextReview(of: $0.reviewedProject, to: date("2026-11-09"), log: $2)
    },
    Case("review a project") { try $1.reviewProject($0.project, on: monday, log: $2) },
    Case("review a project again") { try $1.reviewProject($0.reviewedProject, on: tuesday, log: $2) },
    // A copy deleted keeps its place in the capture order.
    Case("duplicate a task", leaves: ["captureOrder"]) {
      try $1.duplicate(taskID: $0.planned, today: monday, log: $2)
    },
    Case("duplicate a project", leaves: ["captureOrder"]) {
      try $1.duplicate(taskID: $0.project, today: monday, log: $2)
    },
  ]
}

/// The names of the facts that differ between two states, so a failure says what undo lost. A fact that holds the
/// same things in another order is named with "(order)".
private func differences(_ left: LibraryState, _ right: LibraryState) -> [String] {
  zip(Mirror(reflecting: left).children, Mirror(reflecting: right).children).compactMap { pair in
    let (one, other) = (String(describing: pair.0.value), String(describing: pair.1.value))
    guard let label = pair.0.label, one != other else { return nil }
    // A dictionary prints in no fixed order, so the same entries compare equal sorted.
    guard one.sorted() == other.sorted() else { return label }
    return Mirror(reflecting: pair.0.value).displayStyle == .collection ? "\(label) (order)" : nil
  }
}

/// The commands that cannot be taken back yet. Listed on purpose: when one gains an inverse it moves to the list
/// above, because a case here fails once the app can undo it.
private func notUndoableCases() -> [Case] {
  [
    Case("set the default review interval") { try $1.setReviewDefault(.off, log: $2) }
  ]
}

@Suite("When a command is undone and redone")
struct UndoRoundTripTests {
  @Test(
    "undo puts back the whole state, and redo does the command again",
    .scenario("undo-redo", "Every command round-trips"), arguments: undoableCases().map(\.name))
  func undoThenRedoRoundTrips(name: String) throws {
    let test = try #require(undoableCases().first { $0.name == name })
    let fixture = Fixture()
    let commands = fixture.library.commands
    let log = fixture.library.log
    let before = LibraryState.replay(log)

    let events = try test.change(fixture, commands, log)
    let step = try #require(
      before.undoStep(for: events.map(\.payload)), "\(name) has no way to be taken back, but the app offers Undo")
    let after = LibraryState.replay(log + events)
    #expect(after != before, "\(name) changed nothing, so the case proves nothing")

    let undone = commands.append(step.backward, log: log + events)
    let backState = LibraryState.replay(log + events + undone)
    let left = differences(backState, before)
    #expect(left == test.leaves, "undoing \(name) left these facts different: \(left)")
    if test.leaves.isEmpty { #expect(backState == before, "undoing \(name) left the state different") }

    guard step.isRedoable else { return }
    let again = commands.append(step.forward, log: log + events + undone)
    let redoneState = LibraryState.replay(log + events + undone + again)
    #expect(
      redoneState == after, "redoing \(name) left these facts different: \(differences(redoneState, after))")
  }
}

@Suite("When a command has no way to be taken back")
struct NotUndoableTests {
  @Test(
    "it is listed on purpose, and the app does not offer Undo for it", .scenario("undo-redo", "No way back"),
    arguments: notUndoableCases().map(\.name))
  func theCommandIsNotRecordedForUndo(name: String) throws {
    let test = try #require(notUndoableCases().first { $0.name == name })
    let fixture = Fixture()
    let log = fixture.library.log

    let events = try test.change(fixture, fixture.library.commands, log)

    #expect(!events.isEmpty, "\(name) wrote nothing, so the case proves nothing")
    #expect(LibraryState.replay(log).undoStep(for: events.map(\.payload)) == nil)
  }
}
