import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("When the log holds events replay ignored")
struct IgnoredEventsViewModelTests {
  private func library(_ events: [EventEnvelope]) -> LibraryViewModel {
    let library = LibraryViewModel(
      log: InMemoryEventLog(events), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-10-19") })
    library.reload()
    return library
  }

  @Test("settings list each reason with its count")
  func listsCounts() {
    let library = library([
      captured("t1", "milk", lamport: 1), renamed("nope", to: "a", lamport: 2),
      renamed("nope", to: "b", lamport: 3), viewRenamed("gone", to: "x", lamport: 4),
    ])

    #expect(library.ignoredEventLines == ["2 events: item does not exist", "1 event: view does not exist"])
  }

  @Test("a clean log lists nothing")
  func cleanLogListsNothing() {
    #expect(library([captured("t1", "milk")]).ignoredEventLines.isEmpty)
  }
}
