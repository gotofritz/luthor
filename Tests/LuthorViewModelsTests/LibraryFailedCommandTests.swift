import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

private let failLog = [captured("t1", "buy milk", lamport: 1)]

@MainActor
private func makeLibrary() -> (LibraryViewModel, InMemoryEventLog) {
  let log = InMemoryEventLog(failLog)
  let library = LibraryViewModel(
    log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()), today: { date("2026-10-19") })
  library.reload()
  return (library, log)
}

@MainActor
@Suite("When a command fails because the task changed elsewhere")
struct FailedCommandTests {
  @Test("saving a task card says nothing was saved instead of closing it silently")
  func failedSaveSaysSo() throws {
    let (library, log) = makeLibrary()
    library.selection = TaskID("t1")
    library.editCard(.task(TaskID("t1")))
    try log.append([completed("t1", lamport: 2)])

    library.saveCard(
      ofTask: TaskID("t1"),
      TaskCardDraft(title: "buy oat milk", priority: .critical, estimate: nil, due: nil, notes: ""))

    #expect(library.errorMessage != nil)
  }
}
