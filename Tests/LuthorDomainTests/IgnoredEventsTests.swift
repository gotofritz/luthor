import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When replay meets events it cannot apply")
struct IgnoredEventsTests {
  @Test("a clean log ignores nothing")
  func cleanLogIgnoresNothing() {
    let state = LibraryState.replay([captured("t1", "milk", lamport: 1), completed("t1", lamport: 2)])

    #expect(state.ignoredEvents.isEmpty)
    #expect(state.ignoredEventCount == 0)
  }

  @Test("a rename of an item that does not exist is counted as a missing item")
  func renameOfMissingItem() {
    let state = LibraryState.replay([renamed("nope", to: "x")])

    #expect(state.ignoredEvents == [.itemMissing: 1])
  }

  @Test("an edit of a dropped item is counted as a dropped item")
  func editOfDroppedItem() {
    let state = LibraryState.replay([
      captured("t1", "milk", lamport: 1), dropped("t1", lamport: 2), renamed("t1", to: "x", lamport: 3),
    ])

    #expect(state.ignoredEvents == [.itemDropped: 1])
  }

  @Test("completing an item that is already completed is counted as not open")
  func completeTwice() {
    let state = LibraryState.replay([
      captured("t1", "milk", lamport: 1), completed("t1", lamport: 2),
      completed("t1", id: "again", lamport: 3),
    ])

    #expect(state.ignoredEvents == [.itemNotOpen: 1])
  }

  @Test("capturing the same item twice is counted as already existing")
  func captureTwice() {
    let state = LibraryState.replay([
      captured("t1", "milk", lamport: 1), captured("t1", "milk", id: "again", lamport: 2),
    ])

    #expect(state.ignoredEvents == [.alreadyExists: 1])
  }

  @Test("renaming a context that does not exist is counted as a missing context")
  func renameMissingContext() {
    let state = LibraryState.replay([contextRenamed("nope", to: "x")])

    #expect(state.ignoredEvents == [.contextMissing: 1])
  }

  @Test("tagging with a tag that does not exist is counted as a missing tag")
  func tagMissing() {
    let state = LibraryState.replay([captured("t1", "milk", lamport: 1), tagged("t1", with: "nope", lamport: 2)])

    #expect(state.ignoredEvents == [.tagMissing: 1])
  }

  @Test("the counts do not depend on arrival order")
  func orderIndependent() {
    let log = [
      captured("t1", "milk", lamport: 1), dropped("t1", lamport: 2), renamed("t1", to: "x", lamport: 3),
    ]

    #expect(LibraryState.replay(log).ignoredEvents == LibraryState.replay(log.reversed()).ignoredEvents)
  }

  @Test("events appended one by one are counted as a replay counts them")
  func appendCounts() {
    var state = LibraryState.replay([captured("t1", "milk", lamport: 1)])
    state.append([renamed("nope", to: "x", lamport: 2)])

    #expect(state.ignoredEvents == [.itemMissing: 1])
  }
}
