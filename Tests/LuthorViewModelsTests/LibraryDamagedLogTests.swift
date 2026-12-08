import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

/// A log that reports one damaged line until it is quarantined.
private final class DamagedLog: EventLog, @unchecked Sendable {
  var damaged = true
  let events = [captured("t1", "buy milk", lamport: 1)]

  func readAll() throws(EventLogError) -> [EventEnvelope] {
    if damaged { throw .unreadableLine(2) }
    return events
  }
  func append(_ events: [EventEnvelope]) throws(EventLogError) {}
  func readReportingProblems() throws(EventLogError) -> LogReading {
    LogReading(events: events, problems: damaged ? [LogProblem(file: "events.jsonl", line: 2)] : [])
  }
  func quarantineUnreadableLines() throws(EventLogError) -> Int {
    defer { damaged = false }
    return damaged ? 1 : 0
  }
}

@MainActor
private func makeLibrary() -> LibraryViewModel {
  LibraryViewModel(
    log: DamagedLog(), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
    today: { date("2026-10-19") })
}

@MainActor
@Suite("When the log has a damaged line")
struct DamagedLogViewModelTests {
  @Test("the window opens with the readable tasks and says what was left out")
  func opensAndReports() {
    let library = makeLibrary()

    library.reload()

    #expect(library.tasks.map(\.title) == ["buy milk"])
    #expect(library.errorMessage == nil)
    #expect(library.logProblemsMessage?.contains("line 2 of events.jsonl") == true)
  }

  @Test("repairing clears the message")
  func repairingClearsTheMessage() {
    let library = makeLibrary()
    library.reload()

    library.repairLog()

    #expect(library.logProblemsMessage == nil)
    #expect(library.tasks.map(\.title) == ["buy milk"])
  }
}

@MainActor
@Suite("When the log has a damaged line and diagnostics are kept")
struct DamagedLogDiagnosticsTests {
  @Test("the damaged line is reported once, not on every read")
  func reportsTheProblemOnce() {
    let library = makeLibrary()
    var reported: [String] = []
    library.onDiagnostic = { reported.append($0) }

    library.reload()
    library.reload()

    #expect(reported.count == 1)
    #expect(reported.first?.contains("line 2 of events.jsonl") == true)
  }

  @Test("a repaired log is not reported")
  func repairingReportsNothingMore() {
    let library = makeLibrary()
    library.reload()
    var reported: [String] = []
    library.onDiagnostic = { reported.append($0) }

    library.repairLog()

    #expect(reported.isEmpty)
  }
}

/// A log that cannot be read at all.
private struct UnreadableLog: EventLog {
  func readAll() throws(EventLogError) -> [EventEnvelope] { throw .ioFailure("disk went away") }
  func append(_ events: [EventEnvelope]) throws(EventLogError) {}
}

@MainActor
@Suite("When the log cannot be read and diagnostics are kept")
struct UnreadableLogDiagnosticsTests {
  @Test("the failure is reported once, however often the log is read again")
  func reportsTheFailureOnce() {
    let library = LibraryViewModel(
      log: UnreadableLog(), commands: Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()),
      today: { date("2026-10-19") })
    var reported: [String] = []
    library.onDiagnostic = { reported.append($0) }

    library.reload()
    library.reload()

    #expect(reported == ["cannot read the log: disk went away"])
    #expect(library.errorMessage == "disk went away")
  }
}
