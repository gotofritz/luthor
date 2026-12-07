import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let monday = date("2026-10-19")

@MainActor
private func makeLibrary() -> LibraryViewModel {
  let library = LibraryViewModel(
    log: InMemoryEventLog([]), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { monday }, now: { 480 })
  library.reload()
  library.show(.today)
  return library
}

@MainActor
@Suite("When a block of untracked time is undone")
struct BlockUndoViewModelTests {
  @Test("undo takes back a block just added, and redo puts it back")
  func undoTakesBackAnAddedBlock() {
    let library = makeLibrary()
    library.addBlock(title: "lunch", start: 720, end: 780)

    library.undo()
    #expect(library.planBlocks.isEmpty)

    library.redo()
    #expect(library.planBlocks.map(\.title) == ["lunch"])
  }

  @Test("undo puts a changed block back")
  func undoPutsAChangedBlockBack() {
    let library = makeLibrary()
    library.addBlock(title: "lunch", start: 720, end: 780)
    guard let block = library.planBlocks.first else {
      Issue.record("the block was not added")
      return
    }

    library.updateBlock(block.id, title: "long lunch", start: 700, end: 800)
    library.undo()

    #expect(library.planBlocks.map(\.title) == ["lunch"])
    #expect(library.planBlocks.map(\.start) == [720])
  }

  @Test("undo puts a deleted block back")
  func undoPutsADeletedBlockBack() {
    let library = makeLibrary()
    library.addBlock(title: "lunch", start: 720, end: 780)
    guard let block = library.planBlocks.first else {
      Issue.record("the block was not added")
      return
    }

    library.removeBlock(block.id)
    library.undo()

    #expect(library.planBlocks.map(\.title) == ["lunch"])
  }
}
