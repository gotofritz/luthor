import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

/// A seeded generator (SplitMix64), so a failing run can be run again.
private struct FuzzGenerator: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }
}

/// Damages a line the ways a bad disk, a half-synced file or a hostile editor would.
private enum Damage: CaseIterable {
  case truncate, flipByte, deleteRange, duplicateRange, insertJunk, swapNumbers, nullValue, hugeNumber

  func apply(to line: String, using generator: inout FuzzGenerator) -> String {
    var bytes = Array(line.utf8)
    guard !bytes.isEmpty else { return line }
    let spot = Int.random(in: 0..<bytes.count, using: &generator)
    switch self {
    case .truncate:
      bytes.removeSubrange(spot...)
    case .flipByte:
      bytes[spot] = UInt8.random(in: 0...255, using: &generator)
    case .deleteRange:
      bytes.removeSubrange(spot..<min(bytes.count, spot + Int.random(in: 1...8, using: &generator)))
    case .duplicateRange:
      let end = min(bytes.count, spot + Int.random(in: 1...16, using: &generator))
      bytes.insert(contentsOf: bytes[spot..<end], at: spot)
    case .insertJunk:
      let junk = (0..<Int.random(in: 1...6, using: &generator)).map { _ in UInt8.random(in: 0...255, using: &generator)
      }
      bytes.insert(contentsOf: junk, at: spot)
    case .swapNumbers:
      return line.replacingOccurrences(of: #""lamport":\d+"#, with: #""lamport":-1"#, options: .regularExpression)
    case .nullValue:
      return line.replacingOccurrences(of: #":"[^"]*""#, with: ":null", options: .regularExpression)
    case .hugeNumber:
      return line.replacingOccurrences(of: #":\d+"#, with: ":1e999", options: .regularExpression)
    }
    return lossyText(bytes)
  }
}

/// Text from bytes that may be cut or damaged mid-character: read as UTF-8 where it is, else byte for byte.
private func lossyText(_ bytes: some Sequence<UInt8>) -> String {
  let data = Data(bytes)
  return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
}

/// Random, hostile and truncated lines through the log reader and replay: the log must never crash a build, and
/// whatever of it survives must still replay the same in any order.
@Suite("When a log is damaged in any way")
struct ReplayFuzzTests {
  private static let seeds: [UInt64] = Array(1...200)

  private func damaged(
    _ lines: [String], using generator: inout FuzzGenerator
  ) -> [String] {
    lines.map { line in
      Bool.random(using: &generator)
        ? Damage.allCases.randomElement(using: &generator)?.apply(to: line, using: &generator) ?? line : line
    }
  }

  @Test("no damaged line is more than a thrown error or a skipped event", arguments: seeds)
  func damagedLinesNeverTrap(seed: UInt64) throws {
    var generator = FuzzGenerator(state: seed)

    for line in try GoldenLogFixture.lines {
      for damage in Damage.allCases {
        let hurt = damage.apply(to: line, using: &generator)
        _ = try? EventLine.decodeIfKnown(hurt)
        _ = try? EventLine.decode(hurt)
      }
    }
  }

  @Test("a line cut at any byte is an error or an event, never a crash", arguments: try GoldenLogFixture.lines)
  func lineCutAtAnyByte(line: String) {
    let bytes = Array(line.utf8)

    for cut in bytes.indices {
      _ = try? EventLine.decodeIfKnown(lossyText(bytes[..<cut]))
    }
  }

  @Test("whatever decodes from damaged lines replays in any order to the same state", arguments: seeds)
  func survivorsConverge(seed: UInt64) throws {
    var generator = FuzzGenerator(state: seed)
    let survivors = try damaged(GoldenLogFixture.lines, using: &generator)
      .compactMap { try? EventLine.decodeIfKnown($0) }

    let settled = LibraryState.replay(survivors.sorted(by: EventEnvelope.replayOrder))

    #expect(LibraryState.replay(survivors.shuffled(using: &generator)) == settled)
    #expect(LibraryState.replay(survivors + survivors.shuffled(using: &generator)) == settled)
  }

  @Test("an event that decodes from a damaged line encodes and decodes to itself", arguments: seeds)
  func survivorsRoundTrip(seed: UInt64) throws {
    var generator = FuzzGenerator(state: seed)

    for line in try damaged(GoldenLogFixture.lines, using: &generator) {
      guard let event = try? EventLine.decodeIfKnown(line) else { continue }
      #expect(try EventLine.decodeIfKnown(EventLine.encode(event)) == event, "\(line)")
    }
  }

  @Test("a file of damaged lines is read with every intact line kept and each damaged one reported", arguments: seeds)
  func damagedFileIsReadAsMuchAsPossible(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = FuzzGenerator(state: seed)
    let golden = try GoldenLogFixture.lines
    let lines = damaged(golden, using: &generator)
    try (lines.joined(separator: "\n") + "\n").write(to: dir.file("events.jsonl"), atomically: true, encoding: .utf8)

    let reading = try JSONLinesEventLog(fileURL: dir.file("events.jsonl")).readReportingProblems(
      skippingIncompleteTail: false)

    // Damage may add or remove a newline, so the lines are those of the text, not of the list that was damaged.
    let physical = lines.joined(separator: "\n").split(separator: "\n", omittingEmptySubsequences: false).dropLast(0)
    var expected: [EventEnvelope] = []
    var expectedProblems: [LogProblem] = []
    for (index, line) in physical.enumerated() where !line.allSatisfy({ " \t\r".contains($0) }) {
      do {
        if let event = try EventLine.decodeIfKnown(String(line)) { expected.append(event) }
      } catch {
        expectedProblems.append(LogProblem(file: "events.jsonl", line: index + 1))
      }
    }
    #expect(reading.events == expected)
    #expect(reading.problems == expectedProblems)
    // A line left alone still yields its event, wherever the damage fell.
    let intact = try zip(golden, lines).filter { $0 == $1 }.compactMap { try EventLine.decodeIfKnown($0.0) }
    #expect(intact.allSatisfy { reading.events.contains($0) })
  }

  @Test("a log cut at any byte keeps every whole line before the cut", arguments: [1, 7, 13, 29])
  func logCutAtAnyByte(step: Int) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let golden = try GoldenLogFixture.lines
    let all = try GoldenLogFixture.events()
    let bytes = Array((golden.joined(separator: "\n") + "\n").utf8)
    let newlines = bytes.indices.filter { bytes[$0] == 0x0A }

    for cut in stride(from: 0, to: bytes.count, by: step) {
      try Data(bytes[..<cut]).write(to: dir.file("events.jsonl"))
      let whole = newlines.filter { $0 < cut }.count

      let reading = try JSONLinesEventLog(fileURL: dir.file("events.jsonl")).readReportingProblems(
        skippingIncompleteTail: true)

      #expect(reading.events.starts(with: all[..<whole]), "cut at byte \(cut)")
      #expect(reading.events.count <= whole + 1, "cut at byte \(cut)")
      #expect(reading.problems.isEmpty, "cut at byte \(cut)")
    }
  }

  @Test("hostile bytes on one line are reported as that damaged line and leave the rest readable", arguments: seeds)
  func randomBytesAreReported(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = FuzzGenerator(state: seed)
    let good = try EventLine.encode(captured("t1", "buy milk"))
    let junk = (0..<Int.random(in: 1...400, using: &generator)).map { _ in UInt8.random(in: 0...255, using: &generator)
    }
    .filter { $0 != 0x0A }
    var file = Data()
    for part in [Array(good.utf8), [0x0A], junk, [0x0A], Array(good.utf8), [0x0A]] as [[UInt8]] {
      file.append(contentsOf: part)
    }
    try file.write(to: dir.file("events.jsonl"))

    let reading = try JSONLinesEventLog(fileURL: dir.file("events.jsonl")).readReportingProblems(
      skippingIncompleteTail: false)

    #expect(reading.events == [captured("t1", "buy milk"), captured("t1", "buy milk")])
    #expect(reading.problems == [LogProblem(file: "events.jsonl", line: 2)])
  }

  @Test("repair moves a line of bytes that are not text and leaves the events", arguments: seeds)
  func repairMovesLinesThatAreNotText(seed: UInt64) throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    var generator = FuzzGenerator(state: seed)
    let good = try EventLine.encode(captured("t1", "buy milk"))
    var junk: [UInt8] = [0xFF, 0xFE]
    junk += (0..<Int.random(in: 0...200, using: &generator)).map { _ in UInt8.random(in: 0...255, using: &generator) }
      .filter { $0 != 0x0A }
    var file = Data()
    for part in [Array(good.utf8), [0x0A], junk, [0x0A], Array(good.utf8), [0x0A]] as [[UInt8]] {
      file.append(contentsOf: part)
    }
    try file.write(to: dir.file("events.jsonl"))
    let log = JSONLinesEventLog(fileURL: dir.file("events.jsonl"))

    #expect(try log.quarantineUnreadableLines() == 1)

    let reading = try log.readReportingProblems(skippingIncompleteTail: false)
    #expect(reading.events == [captured("t1", "buy milk"), captured("t1", "buy milk")])
    #expect(reading.problems.isEmpty)
    // The bad bytes are kept, byte for byte, where the owner can look at them.
    #expect(try Data(contentsOf: dir.file("events.jsonl.rejected")) == Data(junk + [0x0A]))
  }
}
