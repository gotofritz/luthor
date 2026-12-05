import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

private let milkLog = [captured("t2", "buy milk", lamport: 1)]

@MainActor
@Suite("When Add Tasks turns a task into a project")
struct AddTasksUndoTests {
  @Test("Undo makes it a task again")
  func undoMakesItATaskAgain() {
    let (library, _) = makeInbox(milkLog)
    library.addTasks(to: TaskID("t2"))
    #expect(library.canUndo)

    library.undo()

    #expect(library.tasks.map(\.title) == ["buy milk"])
    #expect(library.shownProject == nil)
  }

  @Test("Undo drops the new task being typed")
  func undoDropsTheNewItem() {
    let (library, _) = makeInbox(milkLog)
    library.addTasks(to: TaskID("t2"))
    #expect(library.newItem != nil)

    library.undo()

    #expect(library.newItem == nil)
  }

  @Test("Redo makes it a project again")
  func redoMakesItAProjectAgain() {
    let (library, _) = makeInbox(milkLog)
    library.addTasks(to: TaskID("t2"))
    library.undo()

    library.redo()

    #expect(library.projects.map(\.title) == ["buy milk"])
  }

  @Test("once a task is filed in it, Undo does not turn it back into a task holding that task")
  func undoKeepsAProjectWithChildren() throws {
    let (library, _) = makeInbox(milkLog)
    library.addTasks(to: TaskID("t2"))
    library.setNewItemTitle("oat milk")
    library.saveNewItem(try #require(library.newItem?.card))

    library.undo()

    #expect(library.projects.map(\.title).contains("buy milk"))
    #expect(library.projects.first { $0.title == "buy milk" }?.tasks.map(\.title) == ["oat milk"])
  }
}
