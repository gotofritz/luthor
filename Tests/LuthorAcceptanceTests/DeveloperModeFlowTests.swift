import Foundation
import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given Developer mode, when I use the app")
struct DeveloperModeFlowTests {
  @Test(
    "what I do is written to the diagnostics log as debug lines with IDs, never with the text of a task",
    .scenario("diagnostics", "IDs, not text"))
  func debugLinesCarryIDsNotText() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    var lines: [String] = []
    library.onDiagnostic = { lines.append($0) }
    library.isDeveloperMode = { true }

    library.capture("call the secret bank")

    let id = try library.task("call the secret bank").short
    let written = try #require(lines.first { $0.hasPrefix("debug: wrote") })
    #expect(written.contains("TaskCaptured") && written.contains("task \(id)"))
    #expect(!lines.contains { $0.contains("secret") })
  }

  @Test(
    "a command that writes nothing leaves no line, so the log holds only what was written",
    .scenario("diagnostics", "Nothing written, nothing logged"))
  func aCommandThatWritesNothingIsNotLogged() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    let bank = try library.task("call bank")
    library.estimate(bank, as: 30)
    var lines: [String] = []
    library.onDiagnostic = { lines.append($0) }
    library.isDeveloperMode = { true }

    library.estimate(bank, as: 30)
    library.estimate(bank, as: 45)

    #expect(lines.count == 1)
    #expect(lines.first?.contains("TaskEstimated") == true)
  }

  @Test(
    "a reload that finds something another Mac wrote says how long it took",
    .scenario("diagnostics", "Reloads are timed"))
  func reloadsAreTimed() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    var lines: [String] = []
    library.onDiagnostic = { lines.append($0) }
    library.isDeveloperMode = { true }

    launchApp(on: url).capture("written elsewhere")
    library.reload()

    #expect(lines.contains { $0.hasPrefix("debug: reload took") && $0.hasSuffix("ms, changed") })
  }

  @Test("with Developer mode off nothing is written about what I do", .scenario("diagnostics", "Nothing while off"))
  func nothingWhileOff() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    var lines: [String] = []
    library.onDiagnostic = { lines.append($0) }

    library.capture("call the bank")

    #expect(lines.isEmpty)
  }

  @Test(
    "an ID from the log, as written or as its first eight characters, takes me to the task, in any context",
    .scenario("diagnostics", "A known ID"))
  func findATaskByID() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    let bank = try library.task("call bank")
    let work = try library.createContext("Work")
    library.capture("write report")
    let report = try library.task("write report")
    library.complete(report)
    library.showContext(.default)

    let result = library.findItem(byID: report.short)

    #expect(result == .found(report))
    #expect(library.currentContext == work)
    #expect(library.selection == report)
    #expect(library.findItem(byID: " \(bank.rawValue.uppercased()) ") == .found(bank))
    #expect(library.currentContext == .default)
  }

  @Test(
    "an ID that matches nothing, or too many items, says so and moves nothing",
    .scenario("diagnostics", "An unknown ID"))
  func findAnUnknownID() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    library.capture("pay tax")

    #expect(library.findItem(byID: "no-such-id") == .notFound)
    #expect(library.findItem(byID: "  ") == .notFound)
    #expect(library.selection == nil)
  }

  @Test(
    "searching id: and the start of an ID narrows the lists to that task", .scenario("diagnostics", "Searching by ID"))
  func searchByID() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("call bank")
    library.capture("pay tax")
    let bank = try library.task("call bank")
    library.show(.projects)

    library.filter.text = "id:\(bank.short)"

    #expect(library.filterResults.map(\.id) == [bank])
  }
}
