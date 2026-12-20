import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@Suite("When an entry is shown in the list")
struct EntryDetailTests {
  @Test("its day, start and minutes come before the text, as far as it has them")
  func detailCarriesWhatTheEntryHas() {
    let all = TaskEntry(
      id: EntryID("n1"), text: "Talk to lawyer", isDone: true, date: date("2024-03-22"), start: 873, minutes: 30)
    let noDuration = TaskEntry(id: EntryID("n2"), text: "x", date: date("2024-03-22"), start: 873, minutes: 0)
    let bare = TaskEntry(id: EntryID("n3"), text: "x")

    #expect(entryDetail(all) == "2024-03-22 14:33 30m")
    #expect(entryDetail(noDuration) == "2024-03-22 14:33 0m")
    #expect(entryDetail(bare) == nil)
  }
}

@MainActor
@Suite("When an entry is ticked in the window")
struct TickEntryViewModelTests {
  private func makeLibrary() -> LibraryViewModel {
    let log = InMemoryEventLog([
      captured("t1", "ask the boss", lamport: 1), modeSet("t1", .multiple, lamport: 2),
      entrySet("n1", task: "t1", "ask about the lawyer", done: false, lamport: 3),
    ])
    let library = LibraryViewModel(
      log: log, commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-10-19") }, now: { 873 })
    library.reload()
    return library
  }

  @Test("it gets the day and time it was ticked with no duration, and unticking clears them")
  func tickingStampsAndUntickingClears() throws {
    let library = makeLibrary()

    library.setEntry(EntryID("n1"), of: TaskID("t1"), done: true)
    let ticked = try #require(library.entries(of: TaskID("t1")).first)
    #expect(entryDetail(ticked) == "2026-10-19 14:33 0m")

    library.setEntry(EntryID("n1"), of: TaskID("t1"), done: false)
    let unticked = try #require(library.entries(of: TaskID("t1")).first)
    #expect(entryDetail(unticked) == nil)
    #expect(unticked.isDone == false)
  }

  @Test("changing its text keeps its times")
  func renamingKeepsTimes() throws {
    let library = makeLibrary()
    library.setEntry(EntryID("n1"), of: TaskID("t1"), done: true)

    library.updateEntry(EntryID("n1"), of: TaskID("t1"), text: "ask about the will")

    let entry = try #require(library.entries(of: TaskID("t1")).first)
    #expect(entry.text == "ask about the will")
    #expect(entryDetail(entry) == "2026-10-19 14:33 0m")
  }
}
