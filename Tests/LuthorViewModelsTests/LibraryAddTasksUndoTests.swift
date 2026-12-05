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
}

@MainActor
@Suite("When a task is added to a task turned into a project")
struct AddedTaskUndoTests {
  private func addedTask() throws -> LibraryViewModel {
    let (library, _) = makeInbox(milkLog)
    library.addTasks(to: TaskID("t2"))
    library.setNewItemTitle("oat milk")
    library.saveNewItem(try #require(library.newItem?.card))
    return library
  }

  @Test("the first Undo deletes the new task")
  func firstUndoDeletesIt() throws {
    let library = try addedTask()

    library.undo()

    #expect(library.projects.first { $0.title == "buy milk" }?.tasks.isEmpty == true)
  }

  @Test("the next Undo makes the project a task again, picked where it was")
  func nextUndoMakesItATask() throws {
    let library = try addedTask()

    library.undo()
    library.undo()

    #expect(library.tasks.map(\.title) == ["buy milk"])
    #expect(library.selection == TaskID("t2"))
  }

  @Test("Undo right after Add Tasks leaves the task picked")
  func undoKeepsThePick() {
    let (library, _) = makeInbox(milkLog)
    library.selection = TaskID("t2")
    library.addTasks(to: TaskID("t2"))

    library.undo()

    #expect(library.selection == TaskID("t2"))
  }

  @Test("Redo does not bring the deleted task back")
  func redoLeavesItDeleted() throws {
    let library = try addedTask()
    library.undo()

    #expect(!library.canRedo)
  }
}
