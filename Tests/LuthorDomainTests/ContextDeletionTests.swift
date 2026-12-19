import LuthorDomain
import LuthorTestSupport
import Testing

private func commands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

private let work = ContextID("work")
private let blockDay = CalendarDate(daysSinceEpoch: 20_000)

private func itemIDs(of state: LibraryState) -> [String] {
  state.export().items.map(\.id.rawValue)
}

private func tagEvent(_ tag: String, in context: String, lamport: UInt64) -> EventEnvelope {
  EventEnvelope(
    id: EventID("tag-\(tag)"), deviceID: DeviceID("mac"), lamport: lamport,
    payload: .tagCreated(TagCreated(tagID: TagID(tag), name: tag, contextID: ContextID(context))))
}

private func blockEvent(_ block: String, in context: String, lamport: UInt64) -> EventEnvelope {
  EventEnvelope(
    id: EventID("block-\(block)"), deviceID: DeviceID("mac"), lamport: lamport,
    payload: .blockSet(
      BlockSet(
        blockID: BlockID(block), contextID: ContextID(context), date: blockDay, start: 720, end: 780, taskID: nil,
        title: "Lunch")))
}

@Suite("When a context is deleted by a command")
struct ContextDeleteCommandTests {
  @Test("it writes ContextDeleted", .scenario("contexts", "Deleted"))
  func deleteContextWritesContextDeleted() throws {
    let log = [contextCreated("work", "Work", lamport: 1)]

    let events = try commands().deleteContext(work, log: log)

    #expect(events == [contextDeleted("work", id: "id-1", lamport: 2)])
  }

  @Test("an unknown context is refused", .scenario("contexts", "Deleting an unknown context"))
  func unknownContextIsRefused() {
    #expect(throws: CommandError.noContext(ContextID("v9"))) {
      try commands().deleteContext(ContextID("v9"), log: [contextCreated("work", "Work", lamport: 1)])
    }
  }

  @Test("the only context left is refused", .scenario("contexts", "The last context"))
  func lastContextIsRefused() {
    #expect(throws: CommandError.lastContext) { try commands().deleteContext(.default, log: []) }
  }

  @Test("the built-in context may go once another is left", .scenario("contexts", "The built-in context"))
  func theDefaultContextMayBeDeleted() throws {
    let log = [contextCreated("work", "Work", lamport: 1)]

    #expect(try commands().deleteContext(.default, log: log).count == 1)
  }
}

@Suite("When a context is deleted")
struct ContextDeletionReplayTests {
  private let log = [
    contextCreated("work", "Work", lamport: 1),
    captured("w1", "report", context: "work", lamport: 2),
    captured("w2", "step", context: "work", under: "w1", lamport: 3),
    captured("d1", "keep me", lamport: 4),
    tagEvent("urgent", in: "work", lamport: 5),
    tagEvent("errand", in: "default", lamport: 6),
    blockEvent("lunch", in: "work", lamport: 7),
    settingChanged(.dayStart, to: "480", context: "work", lamport: 8),
  ]

  @Test("the context leaves the list and the others stay", .scenario("contexts", "The context is gone"))
  func theContextIsGone() {
    let state = LibraryState.replay(log + [contextDeleted("work", lamport: 9)])

    #expect(state.contexts == [ContextItem(id: .default, name: "Default")])
  }

  @Test("its tasks and projects go, and the other contexts' stay", .scenario("contexts", "Its items are gone"))
  func itsItemsAreGone() {
    let state = LibraryState.replay(log + [contextDeleted("work", lamport: 9)])

    #expect(state.context(work).openTasks.isEmpty)
    #expect(state.context(work).projects.isEmpty)
    #expect(!itemIDs(of: state).contains("w1"))
    #expect(!itemIDs(of: state).contains("w2"))
    #expect(state.context(.default).openTasks.map(\.id) == [TaskID("d1")])
  }

  @Test("its tags, blocks and settings go", .scenario("contexts", "Its tags, blocks and settings are gone"))
  func itsTagsBlocksAndSettingsAreGone() {
    let state = LibraryState.replay(log + [contextDeleted("work", lamport: 9)])

    #expect(state.tags(in: work).isEmpty)
    #expect(state.tags(in: .default).map(\.name) == ["errand"])
    #expect(state.blocks(in: work, on: blockDay).isEmpty)
    #expect(state.isOverridden(.dayStart, in: work) == false)
  }

  @Test("it is as if the context had never been, apart from the log", .scenario("contexts", "As if it never was"))
  func theStateEqualsOneThatNeverHadIt() {
    let state = LibraryState.replay(log + [contextDeleted("work", lamport: 9)])
    let never = LibraryState.replay(log.filter { $0.id.rawValue.contains("d1") || $0.id.rawValue.contains("errand") })

    #expect(state.export() == never.export())
  }

  @Test("the arrival order of the events does not matter", .scenario("contexts", "Order does not matter"))
  func orderDoesNotMatter() {
    let events = log + [contextDeleted("work", lamport: 9)]

    #expect(LibraryState.replay(events) == LibraryState.replay(events.reversed()))
  }

  @Test(
    "a task captured in it afterwards, by another Mac, is ignored",
    .scenario("contexts", "Written later by another Mac"))
  func laterCaptureIsIgnored() {
    let state = LibraryState.replay(
      log + [contextDeleted("work", lamport: 9), captured("w3", "late", context: "work", lamport: 10)])

    #expect(!itemIDs(of: state).contains("w3"))
    #expect(state.ignoredEvents == [.contextMissing: 1])
  }

  @Test("the only context left stays", .scenario("contexts", "The last context"))
  func theLastContextStays() {
    let state = LibraryState.replay([contextDeleted("default", lamport: 1)])

    #expect(state.contexts == [ContextItem(id: .default, name: "Default")])
    #expect(state.ignoredEvents == [.invalidPlacement: 1])
  }

  @Test("an unknown context changes nothing", .scenario("contexts", "Deleting an unknown context"))
  func unknownContextIsIgnored() {
    let state = LibraryState.replay([contextDeleted("v9", lamport: 1)])

    #expect(state.ignoredEvents == [.contextMissing: 1])
  }

  @Test(
    "the built-in context goes, and the first one left becomes the default context",
    .scenario("contexts", "The built-in context"))
  func deletingTheBuiltInContext() {
    let state = LibraryState.replay(log + [contextDeleted("default", lamport: 9)])

    #expect(state.contexts.map(\.id) == [work])
    #expect(state.defaultContextID == work)
  }

  @Test(
    "a default context that was deleted falls back to the first one left",
    .scenario("contexts", "The default context chosen"))
  func chosenDefaultContextDeleted() {
    let state = LibraryState.replay(
      log + [
        settingChanged(.defaultContextID, to: "work", lamport: 9), contextDeleted("work", lamport: 10),
      ])

    #expect(state.defaultContextID == .default)
  }
}
