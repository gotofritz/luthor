import LuthorDomain
import LuthorStore
import Testing

/// A seeded generator (SplitMix64), so a failing shuffle can be run again.
private struct SeededGenerator: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }
}

/// The golden log holds every event type, so a property that holds for it holds for each of them.
@Suite("When the events of every type reach a device in any way")
struct ReplayConvergenceTests {
  private static let seeds: [UInt64] = Array(1...200)

  private func events() throws -> [EventEnvelope] {
    try GoldenLogFixture.events()
  }

  private func settled(_ all: [EventEnvelope]) -> LibraryState {
    LibraryState.replay(all.sorted(by: EventEnvelope.replayOrder))
  }

  @Test("any shuffle replays to the same state", arguments: seeds)
  func anyShuffleReplaysToTheSameState(seed: UInt64) throws {
    let all = try events()
    var generator = SeededGenerator(state: seed)

    #expect(LibraryState.replay(all.shuffled(using: &generator)) == LibraryState.replay(all))
  }

  @Test("any shuffle with some events repeated replays to the same state", arguments: seeds)
  func shuffleWithDuplicatesReplaysToTheSameState(seed: UInt64) throws {
    let all = try events()
    var generator = SeededGenerator(state: seed)
    let repeated = all.filter { _ in Bool.random(using: &generator) }

    #expect(LibraryState.replay((all + repeated).shuffled(using: &generator)) == LibraryState.replay(all))
  }

  @Test("two devices that saw different parts first end with the same state", arguments: seeds)
  func twoDevicesConverge(seed: UInt64) throws {
    let all = try events()
    var generator = SeededGenerator(state: seed)
    let mine = all.filter { _ in Bool.random(using: &generator) }
    let theirs = all.filter { _ in Bool.random(using: &generator) }
    let seen = Set((mine + theirs).map(\.id))
    let unseen = all.filter { !seen.contains($0.id) }

    let aliceFirst = LibraryState.replay(mine + theirs + unseen)
    let bobFirst = LibraryState.replay(theirs.shuffled(using: &generator) + mine.reversed() + unseen)

    #expect(aliceFirst == bobFirst)
    #expect(aliceFirst == LibraryState.replay(all))
  }

  @Test("events that tie on their counter replay the same in any order", arguments: seeds)
  func tiesOnTheCounterReplayTheSame(seed: UInt64) throws {
    // Squeezing the counters together makes most events concurrent, so the device and event IDs break the ties.
    let squeezed = try events().map {
      EventEnvelope(id: $0.id, deviceID: $0.deviceID, lamport: $0.lamport / 4, payload: $0.payload)
    }
    var generator = SeededGenerator(state: seed)

    #expect(LibraryState.replay(squeezed.shuffled(using: &generator)) == LibraryState.replay(squeezed))
  }

  @Test("a state kept up by appending equals one replayed whole, whichever event it was cut at")
  func appendingEqualsReplayingWhole() throws {
    let all = try events().sorted(by: EventEnvelope.replayOrder)
    let whole = LibraryState.replay(all)

    for cut in all.indices {
      var state = LibraryState.replay(Array(all[..<cut]))
      state.append(Array(all[cut...]))
      #expect(state == whole, "cut before event \(all[cut].id) (\(all[cut].payload))")
    }
  }

  @Test("a state kept up one event at a time equals one replayed whole")
  func appendingOneAtATimeEqualsReplayingWhole() throws {
    let all = try events().sorted(by: EventEnvelope.replayOrder)
    var state = LibraryState.replay([])

    for event in all { state.append([event]) }

    #expect(state == LibraryState.replay(all))
  }

  @Test("every prefix replays to the same state whatever order it arrives in", arguments: seeds)
  func everyPrefixConverges(seed: UInt64) throws {
    let all = try events().sorted(by: EventEnvelope.replayOrder)
    var generator = SeededGenerator(state: seed)
    let prefix = Array(all[..<Int.random(in: 0...all.count, using: &generator)])

    #expect(LibraryState.replay(prefix.shuffled(using: &generator)) == settled(prefix))
  }
}
