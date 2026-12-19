import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a log with times is compacted")
struct LogCompactorClockTests {
  private let compactedAt = Timestamp(secondsSince1970: 1_796_816_221)
  private let reviewedAt = Timestamp(secondsSince1970: 1_792_402_200)

  private func timed(_ event: EventEnvelope, at time: Timestamp) -> EventEnvelope {
    EventEnvelope(
      id: event.id, deviceID: event.deviceID, lamport: event.lamport, payload: event.payload, writtenAt: time)
  }

  @Test(
    "the rebuilt library carries the time of the compaction, the carried-over review keeps its own",
    .scenario("log-compaction", "Times after a compaction"))
  func timesOfRebuiltAndCarriedOverEvents() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(
      environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    try config.makeEventLog().append([
      captured("t1", "milk", id: "e1", lamport: 1),
      timed(dayReviewed(on: "2026-10-19", id: "e2", lamport: 2), at: reviewedAt),
    ])

    try LogCompactor.compact(
      configuration: config, ids: SequentialIDs(), clock: FixedWallClock(compactedAt), stamp: "s")

    let after = try config.makeEventLog().readAll()
    let review = after.filter { if case .dayReviewed = $0.payload { true } else { false } }
    let rest = after.filter { if case .dayReviewed = $0.payload { false } else { true } }
    #expect(review.map(\.writtenAt) == [reviewedAt])
    #expect(!rest.isEmpty)
    #expect(rest.allSatisfy { $0.writtenAt == compactedAt })
  }
}
