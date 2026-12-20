import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

/// A small deterministic generator, so a failing log can be rebuilt from its seed.
private struct SeededRandom: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }
}

/// One random draw: the pieces an event is built from, and which kind of event it is.
private struct Draw {
  let task: String
  let other: String
  let day: String
  let minutes: Int
  let start: Int
  let count: Int
  let lamport: UInt64
  let choice: Int
  let flip: Bool
  let project: String

  private var id: String { "f\(count)" }

  func event() -> EventEnvelope {
    choice < 20 ? planningEvent() : choice < 40 ? otherEvent() : libraryEvent()
  }

  private func planningEvent() -> EventEnvelope {
    let (id, lamport, task, day) = (id, lamport, task, day)
    let block = "b\(count % 6)"
    switch choice {
    case 0: return completed(task, id: id, lamport: lamport)
    case 1: return completed(task, id: id, on: day, lamport: lamport)
    case 2: return dropped(task, id: id, lamport: lamport)
    case 3: return reopened(task, id: id, lamport: lamport)
    case 4, 5, 6: return scheduled(task, on: day, id: id, lamport: lamport)
    case 7: return unscheduled(task, id: id, lamport: lamport)
    case 8, 9: return estimated(task, as: minutes, id: id, lamport: lamport)
    case 10: return startSet(task, start, on: day, id: id, lamport: lamport)
    case 11, 12:
      return taskBlockSet(block, task: task, start, start + minutes, on: day, id: id, lamport: lamport)
    case 13:
      return taskBlockSet(
        block, task: task, start, start + minutes, on: day, context: "work", id: id, lamport: lamport)
    case 14: return untrackedBlockSet("u\(count % 3)", "lunch", 720, 780, on: day, id: id, lamport: lamport)
    case 15: return blockTicked(block, done: flip, id: id, lamport: lamport)
    case 16: return blockDeleted(block, id: id, lamport: lamport)
    case 17: return delegated(task, to: "ann", followUp: flip ? day : nil, id: id, lamport: lamport)
    case 18: return reclaimed(task, id: id, lamport: lamport)
    default: return movedToContext(task, toContext: flip ? "work" : "default", id: id, lamport: lamport)
    }
  }

  private func libraryEvent() -> EventEnvelope {
    let (id, lamport, task, day) = (id, lamport, task, day)
    switch choice {
    case 40: return renamed(task, to: "renamed \(count)", id: id, lamport: lamport)
    case 41: return noted(task, flip ? "a note \(count)" : nil, id: id, lamport: lamport)
    case 42: return prioritized(task, as: flip ? .critical : .important, id: id, lamport: lamport)
    case 43: return deferUntilSet(task, on: flip ? day : nil, id: id, lamport: lamport)
    case 44: return repeatSet(task, flip ? RepeatRule(every: 2, unit: .week) : nil, id: id, lamport: lamport)
    case 45: return recurred(task, as: "r\(count)", due: day, id: id, lamport: lamport)
    case 46: return reviewIntervalSet(project, to: nil, id: id, lamport: lamport)
    case 47: return projectReviewed(project, on: day, id: id, lamport: lamport)
    case 48: return reviewDateSet(project, to: day, id: id, lamport: lamport)
    case 49: return untagged(task, from: "tag", id: id, lamport: lamport)
    case 50: return kindChanged(project, to: flip ? .sequential : .parallel, id: id, lamport: lamport)
    case 51: return captured("n\(count)", "new \(count)", id: id, under: project, lamport: lamport)
    case 52:
      return flip
        ? contextDeleted("work", id: id, lamport: lamport) : contextCreated("work", "Work", id: id, lamport: lamport)
    default: return tagDeleted("tag", id: id, lamport: lamport)
    }
  }

  private func otherEvent() -> EventEnvelope {
    let (id, lamport, task, day) = (id, lamport, task, day)
    let entry = "e\(count % 5)"
    let tip = "tip\(count % 3)"
    let uid = "uid\(count % 3)"
    switch choice {
    case 20: return taskDeleted(task, id: id, lamport: lamport)
    case 21: return duplicated(task, as: "d\(count)", id: id, lamport: lamport)
    case 22: return duplicated(other, as: "c\(count)", id: id, lamport: lamport)
    case 23: return timeLogged(task, on: day, minutes: minutes, id: id, lamport: lamport)
    case 24: return unplannedTimeLogged(minutes, on: day, id: id, lamport: lamport)
    case 25: return dayReviewed(on: day, note: "done", id: id, lamport: lamport)
    case 26: return planOrdered([task, other], on: day, id: id, lamport: lamport)
    case 27: return modeSet(task, flip ? .multiple : .multiple, id: id, lamport: lamport)
    case 28:
      return entrySet(
        entry, task: task, "entry", done: flip, on: day, at: start, minutes: minutes, id: id, lamport: lamport)
    case 29: return entryRemoved(entry, task: task, id: id, lamport: lamport)
    case 30: return tipSet(tip, "a tip", id: id, lamport: lamport)
    case 31: return tipShown(tip, on: day, id: id, lamport: lamport)
    case 32:
      return calendarEventImported(uid, "meeting", on: day, from: start, to: start + 60, id: id, lamport: lamport)
    case 33: return calendarEventMatched(uid, to: task, id: id, lamport: lamport)
    case 34: return calendarEventRemoved(uid, id: id, lamport: lamport)
    case 35: return completionDated(task, on: day, id: id, lamport: lamport)
    case 36: return dueSet(task, on: flip ? day : nil, id: id, lamport: lamport)
    case 37: return moved(task, to: project, id: id, lamport: lamport)
    case 38: return flip ? demoted(project, id: id, lamport: lamport) : promoted(task, id: id, lamport: lamport)
    default: return tagged(task, with: "tag", id: id, lamport: lamport)
    }
  }
}

@Suite("When logs of every kind of plan and review event are compacted")
struct LogCompactorStressTests {
  private static let days = (19...26).map { "2026-10-\($0)" }

  /// A log of tasks and projects with random events over them, many of which replay ignores, as in a real log.
  private static func log(seed: UInt64, length: Int) -> [EventEnvelope] {
    var random = SeededRandom(state: seed)
    var lamport: UInt64 = 0
    var count = 0
    func nextLamport() -> UInt64 {
      lamport += 1
      count += 1
      return lamport
    }
    func pick<T>(_ options: [T]) -> T { options[Int.random(in: 0..<options.count, using: &random)] }
    var events: [EventEnvelope] = [
      contextCreated("work", "Work", id: "x0", lamport: nextLamport()),
      tagCreated("tag", "tag", id: "x1", lamport: nextLamport()),
    ]
    for project in 0..<3 {
      events.append(
        projectCreated("p\(project)", "project \(project)", id: "x-p\(project)", lamport: nextLamport()))
    }
    for task in 0..<10 {
      events.append(
        captured(
          "t\(task)", "task \(task)", id: "x-t\(task)", under: task % 3 == 0 ? "p\(task % 3)" : nil,
          lamport: nextLamport()))
    }
    let tasks = (0..<10).map { "t\($0)" }
    for _ in 0..<length {
      let draw = Draw(
        task: pick(tasks), other: pick(tasks), day: pick(days), minutes: pick([5, 15, 30, 60, 120]),
        start: pick([480, 540, 600, 660, 780]), count: count, lamport: nextLamport(),
        choice: Int.random(in: 0..<54, using: &random), flip: pick([true, false]), project: pick(["p0", "p1", "p2"]))
      events.append(draw.event())
    }
    return events
  }

  /// The reason a compaction of these events is refused, or `nil` when it goes through.
  private static func refusal(of events: [EventEnvelope]) throws -> String? {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let config = LuthorConfiguration(environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
    try config.makeEventLog().append(events)
    do {
      try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")
      return nil
    } catch {
      let text = "\(error)"
      return text.firstRange(of: "(the ").map { String(text[$0.lowerBound...].prefix(60)) } ?? text
    }
  }

  /// Drops every event that is not needed for the refusal, so the log that is left shows the cause.
  private static func shrunk(_ events: [EventEnvelope], reason: String) throws -> [EventEnvelope] {
    var kept = events
    var index = kept.count - 1
    while index >= 0 {
      var trial = kept
      trial.remove(at: index)
      if try refusal(of: trial) == reason { kept = trial }
      index -= 1
    }
    return kept
  }

  @Test("compacting never refuses a log the app could have written", .scenario("log-compaction", "Random logs"))
  func randomLogsCompact() throws {
    var failures: [String: UInt64] = [:]
    for seed in UInt64(0)..<300 {
      let dir = try TemporaryDirectory()
      defer { dir.remove() }
      let config = LuthorConfiguration(
        environment: ["LUTHOR_LOG": dir.file("events.jsonl").path], home: dir.url)
      try config.makeEventLog().append(Self.log(seed: seed, length: 100))
      do {
        try LogCompactor.compact(configuration: config, ids: SequentialIDs(), stamp: "s")
      } catch {
        let reason = "\(error)".replacingOccurrences(
          of: #"\([0-9a-f-]{8,}[^)]*\)"#, with: "(…)", options: .regularExpression)
        let key = String(reason.prefix(160))
        failures[key] = min(failures[key] ?? seed, seed)
      }
    }
    for (_, seed) in failures {
      let events = Self.log(seed: seed, length: 100)
      let reason = try Self.refusal(of: events) ?? ""
      let small = try Self.shrunk(events, reason: reason)
      print("SHRUNK seed \(seed) \(reason)")
      for event in small { print("   \(event.lamport) \(event.payload)") }
    }
    #expect(failures.isEmpty, "first failing seed of each reason: \(failures)")
  }
}
