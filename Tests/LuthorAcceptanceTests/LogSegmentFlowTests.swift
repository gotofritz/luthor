import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given a Mac whose log file has outgrown the segment size")
struct LogSegmentFlowTests {
  /// Small enough that every few captures seal the file.
  private let small = 1_500

  private func segments(in folder: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
      .filter { $0.hasPrefix("events-desk+") }
  }

  @Test(
    "its old events are sealed into numbered segment files and new ones go to a fresh file",
    .scenario("log-segments", "A sealed file in the window"))
  func fullFileIsSealed() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: small)

    for number in 1...30 { desk.capture("task \(number)") }

    let sealed = try segments(in: dropbox.url)
    #expect(sealed.first == "events-desk+000001.jsonl")
    #expect(sealed.count > 1)
    #expect(FileManager.default.fileExists(atPath: dropbox.file("events-desk.jsonl").path))
  }

  @Test(
    "a sealed segment never changes again, however much is captured after it",
    .scenario("log-segments", "A segment never changes"))
  func sealedSegmentIsImmutable() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: small)
    for number in 1...30 { desk.capture("task \(number)") }
    let first = dropbox.file("events-desk+000001.jsonl")
    let before = try Data(contentsOf: first)

    for number in 31...60 { desk.capture("task \(number)") }

    #expect(try Data(contentsOf: first) == before)
  }

  @Test(
    "the other Mac sees every task, those in segments and those in the open file",
    .scenario("log-segments", "Other Mac reads segments"))
  func otherMacReadsAcrossSegments() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: small)
    let laptop = launchApp(sharing: dropbox.url, as: "laptop")
    laptop.reload()

    for number in 1...30 { desk.capture("task \(number)") }
    laptop.reload()
    for number in 31...40 { desk.capture("task \(number)") }
    laptop.reload()

    #expect(Set(laptop.tasks.map(\.title)) == Set((1...40).map { "task \($0)" }))
  }

  @Test("the Mac that wrote them has every task after it opens the app again", .scenario("log-segments", "Reopening"))
  func reopeningKeepsEveryTask() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: small)
    for number in 1...30 { desk.capture("task \(number)") }

    let reopened = launchApp(sharing: dropbox.url, as: "desk", segmentBytes: small)

    #expect(Set(reopened.tasks.map(\.title)) == Set((1...30).map { "task \($0)" }))
  }
}
