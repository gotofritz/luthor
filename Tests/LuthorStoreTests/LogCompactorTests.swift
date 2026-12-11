import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When the log is compacted")
struct LogCompactorTests {
  private let manyEdits: [EventEnvelope] = [
    captured("t1", "milk", id: "e1", lamport: 1),
    renamed("t1", to: "buy milk", id: "e2", lamport: 2),
    renamed("t1", to: "buy oat milk", id: "e3", lamport: 3),
    renamed("t1", to: "buy oat milk today", id: "e4", lamport: 4),
    settingChanged(.themeAccent, to: "alpine", context: "default", id: "e5", lamport: 5),
  ]

  private func configuration(logAt file: URL) -> LuthorConfiguration {
    LuthorConfiguration(environment: ["LUTHOR_LOG": file.path], home: file.deletingLastPathComponent())
  }

  @Test("the library is the same afterwards, in fewer events")
  func theLibraryIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(manyEdits)
    let before = LibraryState.replay(try config.makeEventLog().readAll()).export()

    let result = try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "20261019-1200")

    let after = try config.makeEventLog().readAll()
    #expect(LibraryState.replay(after).export() == before)
    #expect(result.eventsBefore == 5)
    #expect(result.eventsAfter == after.count)
    #expect(after.count < 5)
  }

  @Test("a deleted context's plan and reviews are not carried over, and the compaction goes through")
  func aDeletedContextLeavesNothingBehind() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    let day = CalendarDate(daysSinceEpoch: 20_000)
    let events: [EventEnvelope] = [
      captured("t1", "milk", id: "e1", lamport: 1),
      contextCreated("work", "Work", id: "e2", lamport: 2),
      EventEnvelope(
        id: EventID("e3"), deviceID: DeviceID("mac"), lamport: 3,
        payload: .dayBlockSet(
          DayBlockSet(
            blockID: BlockID("b1"), contextID: ContextID("work"), date: day, title: "Lunch", start: 720, end: 780))),
      EventEnvelope(
        id: EventID("e4"), deviceID: DeviceID("mac"), lamport: 4,
        payload: .unplannedTimeLogged(UnplannedTimeLogged(contextID: ContextID("work"), date: day, minutes: 30))),
      captured("w1", "report", id: "e6", context: "work", lamport: 3),
      EventEnvelope(
        id: EventID("e7"), deviceID: DeviceID("mac"), lamport: 4,
        payload: .taskTimeLogged(TaskTimeLogged(taskID: TaskID("w1"), date: day, minutes: 45))),
      contextDeleted("work", id: "e5", lamport: 5),
    ]
    try config.makeEventLog().append(events)

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.contexts.map(\.name) == ["Default"])
    #expect(after.blocks(in: ContextID("work"), on: day).isEmpty)
    #expect(after.export().items.map(\.title) == ["milk"])
  }

  @Test("the old log and a YAML copy are kept in a backup folder")
  func theOldLogIsBackedUp() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(manyEdits)
    let original = try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8)

    let result = try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "20261019-1200")

    #expect(result.backupFolder.lastPathComponent == "compact-20261019-1200")
    let copy = try String(contentsOf: result.backupFolder.appendingPathComponent("events.jsonl"), encoding: .utf8)
    #expect(copy == original)
    let yaml = try String(contentsOf: result.backupFolder.appendingPathComponent("library.yml"), encoding: .utf8)
    #expect(yaml.contains("buy oat milk today"))
  }

  @Test("in a shared folder every device's file is replaced by this device's one")
  func aSharedFolderEndsWithOneFile() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let other = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("phone"))
    try other.append([captured("t2", "call mum", id: "p1", device: "phone", lamport: 1)])
    try config.makeEventLog().append(manyEdits)

    let result = try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let names = try FileManager.default.contentsOfDirectory(atPath: dir.url.path)
      .filter(DeviceFilesEventLog.isDeviceLog(named:))
    #expect(names == ["events-mac.jsonl"])
    #expect(LibraryState.replay(try config.makeEventLog().readAll()).export().items.count == 2)
    let kept = try FileManager.default.contentsOfDirectory(atPath: result.backupFolder.path)
    #expect(kept.contains("events-phone.jsonl") && kept.contains("events-mac.jsonl"))
  }

  @Test("another device's file is set aside, not deleted, so events it gained late are not lost")
  func anotherDevicesFileIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let other = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("phone"))
    try other.append([captured("t2", "call mum", id: "p1", device: "phone", lamport: 1)])
    try config.makeEventLog().append(manyEdits)

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let setAside = dir.url.appendingPathComponent("events-phone.jsonl.compacted-s")
    #expect(try String(contentsOf: setAside, encoding: .utf8).contains("call mum"))
  }

  @Test("an empty library leaves an empty log")
  func anEmptyLibraryLeavesAnEmptyLog() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))

    let result = try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    #expect(result.eventsAfter == 0)
    #expect(try config.makeEventLog().readAll().isEmpty)
  }

  @Test("an unreadable log is left as it is and nothing is backed up")
  func anUnreadableLogIsLeftAlone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    try "garbage\n".write(to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)
    let config = configuration(logAt: dir.file("events.jsonl"))

    #expect(throws: EventLogError.unreadableLine(1)) {
      try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")
    }
    #expect(try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8) == "garbage\n")
    #expect(!FileManager.default.fileExists(atPath: dir.file("backups").path))
  }

  @Test("the plan of the days and the daily review are kept")
  func thePlanAndTheReviewAreKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(
      manyEdits + [
        planOrdered(["t1"], on: "2026-10-20", id: "e6", lamport: 6),
        dayCapacitySet(120, on: "2026-10-20", id: "e7", lamport: 7),
        dayHoursSet(540, 1020, on: "2026-10-20", id: "e8", lamport: 8),
        timeLogged("t1", on: "2026-10-19", minutes: 30, id: "e9", lamport: 9),
        dayReviewed(on: "2026-10-19", note: "good day", id: "e10", lamport: 10),
      ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(before.export() == after.export())
    let kept = try config.makeEventLog().readAll().filter(\.payload.isBeyondExport)
    #expect(kept.count == 5)
  }

  @Test("a start time set the old way and cleared by planning the task again does not come back")
  func aClearedStartTimeStaysCleared() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1), scheduled("t1", on: "2026-10-20", id: "e2", lamport: 2),
      startSet("t1", 540, on: "2026-10-20", id: "e3", lamport: 3), unscheduled("t1", id: "e4", lamport: 4),
      scheduled("t1", on: "2026-10-20", id: "e5", lamport: 5),
      captured("t2", "post", id: "e6", lamport: 6), scheduled("t2", on: "2026-10-21", id: "e7", lamport: 7),
      startSet("t2", 600, on: "2026-10-21", id: "e8", lamport: 8),
    ])

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.startMinute(of: TaskID("t1"), on: date("2026-10-20")) == nil)
    #expect(after.startMinute(of: TaskID("t2"), on: date("2026-10-21")) == 600)
  }

  @Test("imported calendar events survive a compaction, in the context they were imported into")
  func importedCalendarEventsAreKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(
      manyEdits + [
        contextCreated("work", "Work", id: "c1", lamport: 6),
        calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, context: "work", lamport: 7),
        calendarEventImported("b", "Gone", on: "2026-12-10", from: 600, to: 630, context: "work", lamport: 8),
        calendarEventRemoved("b", lamport: 9),
      ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    let day = try #require(CalendarDate(isoString: "2026-12-10"))
    #expect(after.importedEvents(in: ContextID("work"), on: day).map(\.title) == ["Standup"])
  }

  @Test("an imported event stays matched to its task after a compaction")
  func matchedCalendarEventsAreKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(
      manyEdits + [
        calendarEventImported("a", "Standup", on: "2026-12-10", from: 540, to: 570, lamport: 6),
        calendarEventMatched("a", to: "t1", lamport: 7),
      ])
    let before = LibraryState.replay(try config.makeEventLog().readAll())

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(before.firstDifferenceInPlanAndReview(from: after) == nil)
    #expect(after.matchedTask(of: ImportedEventKey(calendarID: "cal", uid: "a", occurrence: nil)) == TaskID("t1"))
  }

  @Test("the steps split off from a task are still linked to it afterwards")
  func theStepLinksAreKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(
      manyEdits + [
        duplicated("t1", as: "t2", id: "e6", lamport: 6), splitOff("t2", from: "t1", id: "e7", lamport: 7),
        duplicated("t2", as: "t3", id: "e8", lamport: 8), splitOff("t3", from: "t2", id: "e9", lamport: 9),
      ])

    try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")

    let after = LibraryState.replay(try config.makeEventLog().readAll())
    #expect(after.steps(of: TaskID("t3")) == [TaskID("t1"), TaskID("t2"), TaskID("t3")])
    #expect(after.splitRoot(of: TaskID("t3")) == TaskID("t1"))
  }

  @Test("a log with events of a type this build does not know is refused and left as it is")
  func aNewerBuildsEventsAreNotDeleted() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = configuration(logAt: dir.file("events.jsonl"))
    try config.makeEventLog().append(manyEdits)
    let newer = #"{"data":{},"device":"mac","id":"n1","lamport":9,"type":"TaskTeleported"}"# + "\n"
    let handle = try FileHandle(forWritingTo: dir.file("events.jsonl"))
    try handle.seekToEnd()
    try handle.write(contentsOf: Data(newer.utf8))
    try handle.close()
    let original = try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8)

    #expect(throws: EventLogError.self) {
      try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")
    }
    #expect(try String(contentsOf: dir.file("events.jsonl"), encoding: .utf8) == original)
    #expect(!FileManager.default.fileExists(atPath: dir.file("backups").path))
  }

  @Test("a device's file that grew since it was read is not deleted")
  func aFileThatGrewIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_SYNC_DIR": dir.url.path, "LUTHOR_DEVICE_ID": "mac"], home: dir.url)
    let other = DeviceFilesEventLog(directory: dir.url, deviceID: DeviceID("phone"))
    try other.append([captured("t2", "call mum", id: "p1", device: "phone", lamport: 1)])
    try config.makeEventLog().append(manyEdits)

    #expect(throws: EventLogError.self) {
      try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s") {
        try other.append([captured("t3", "late", id: "p2", device: "phone", lamport: 2)])
      }
    }

    let phone = try String(contentsOf: dir.file("events-phone.jsonl"), encoding: .utf8)
    #expect(phone.contains("late"))
    let mac = try config.makeEventLog().readAll()
    #expect(mac.count >= 5)
  }
}
