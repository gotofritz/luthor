import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When an edit is ordered after the completion of the item")
struct EditsOnCompletedItemsTests {
  private func completedItem(after edit: EventEnvelope) -> TaskItem? {
    let log = [captured("t1", "buy milk", lamport: 1), completed("t1", lamport: 2), edit]
    return LibraryState.replay(log).view(.default).completedTasks.first?.item
  }

  @Test("a rename still applies")
  func renameApplies() {
    #expect(completedItem(after: renamed("t1", to: "buy oat milk", lamport: 3))?.title == "buy oat milk")
  }

  @Test("a note still applies")
  func noteApplies() {
    #expect(completedItem(after: noted("t1", "oat", lamport: 3))?.notes == "oat")
  }

  @Test("a priority still applies")
  func priorityApplies() {
    #expect(completedItem(after: prioritized("t1", as: .critical, lamport: 3))?.priority == .critical)
  }

  @Test("an estimate still applies")
  func estimateApplies() {
    #expect(completedItem(after: estimated("t1", as: 30, lamport: 3))?.estimate == 30)
  }

  @Test("a tag still applies")
  func tagApplies() {
    let log = [
      tagCreated("g1", "home", lamport: 1), captured("t1", "buy milk", lamport: 2), completed("t1", lamport: 3),
      tagged("t1", with: "g1", lamport: 4),
    ]

    #expect(LibraryState.replay(log).tags(of: TaskID("t1")).map(\.name) == ["home"])
  }

  @Test("a due date still applies")
  func dueDateApplies() {
    let log = [
      captured("t1", "buy milk", lamport: 1), completed("t1", lamport: 2), dueSet("t1", on: "2026-12-24", lamport: 3),
    ]

    #expect(LibraryState.replay(log).dueDate(of: TaskID("t1"))?.date == CalendarDate(year: 2026, month: 12, day: 24))
  }

  @Test("a dropped item still ignores edits")
  func droppedItemIgnoresEdits() {
    let log = [captured("t1", "buy milk", lamport: 1), dropped("t1", lamport: 2), renamed("t1", to: "x", lamport: 3)]

    #expect(LibraryState.replay(log).view(.default).completedTasks.first?.item.title == "buy milk")
  }
}
