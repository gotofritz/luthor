/// A moment of real time, as whole seconds since 1970-01-01 00:00:00 UTC. The domain imports nothing, so the
/// type holds the count and the log text (`2026-12-09T11:37:01Z`) is made and read in the store.
public struct Timestamp: Equatable, Hashable, Comparable, Sendable {
  public let secondsSince1970: Int64

  public init(secondsSince1970: Int64) {
    self.secondsSince1970 = secondsSince1970
  }

  public static func < (lhs: Timestamp, rhs: Timestamp) -> Bool {
    lhs.secondsSince1970 < rhs.secondsSince1970
  }
}

/// Tells commands what time it is, so an event can record when it was written. Injected, as the reducers
/// never read a clock; nothing replays from it.
public protocol WallClock {
  func now() -> Timestamp
}
