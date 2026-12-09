import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given the app runs with a wall clock, when tasks are captured")
struct WallClockFlowTests {
  private static let morning = Timestamp(secondsSince1970: 1_792_402_200)  // 2026-10-19T09:30:00Z

  private func lines(of url: URL) throws -> [String] {
    try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
  }

  @Test("each event line in the log says when it was written")
  func eachLineSaysWhen() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let clock = FixedWallClock(Self.morning)
    let library = launchApp(on: dir.file("events.jsonl"), clock: clock)

    library.capture("buy milk")
    clock.time = Timestamp(secondsSince1970: Self.morning.secondsSince1970 + 90)
    library.capture("call mum")

    let written = try lines(of: dir.file("events.jsonl"))
    #expect(written.count == 2)
    #expect(written[0].hasPrefix(#"{"at":"2026-10-19T09:30:00Z","#))
    #expect(written[1].hasPrefix(#"{"at":"2026-10-19T09:31:30Z","#))
  }

  @Test("opening the log again shows the same tasks and keeps the times")
  func reopeningKeepsTheTimes() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    launchApp(on: url, clock: FixedWallClock(Self.morning)).capture("buy milk")

    let reopened = launchApp(on: url)

    #expect(reopened.tasks.map(\.title) == ["buy milk"])
    #expect(try JSONLinesEventLog(fileURL: url).readAll().map(\.writtenAt) == [Self.morning])
  }

  @Test("a log written before the time existed still opens, and only new lines get one")
  func anOldLogStillOpens() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    try JSONLinesEventLog(fileURL: url).append([captured("t1", "old task", lamport: 1)])

    let library = launchApp(on: url, clock: FixedWallClock(Self.morning))
    library.capture("new task")

    #expect(Set(library.tasks.map(\.title)) == ["old task", "new task"])
    #expect(try JSONLinesEventLog(fileURL: url).readAll().map(\.writtenAt) == [nil, Self.morning])
  }
}
