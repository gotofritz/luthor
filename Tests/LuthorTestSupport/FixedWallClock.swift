import LuthorDomain

/// A wall clock that stands still until a test moves it.
public final class FixedWallClock: WallClock, @unchecked Sendable {
  public var time: Timestamp

  public init(_ time: Timestamp) {
    self.time = time
  }

  public func now() -> Timestamp {
    time
  }
}
