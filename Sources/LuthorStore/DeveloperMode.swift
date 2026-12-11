import Foundation

/// Whether Developer mode is on: the switch in the Developer menu that makes the diagnostics log verbose. It is kept
/// per device by the app, never in the event log, and switches itself off 24 hours after it was turned on, so a
/// forgotten switch does not go on filling the disk.
public struct DeveloperMode: Codable, Equatable, Sendable {
  /// How long Developer mode stays on after it was turned on.
  public static let lasts: TimeInterval = 24 * 3600

  /// When it was turned on, `nil` while it is off.
  public let turnedOnAt: Date?

  public init(turnedOnAt: Date? = nil) {
    self.turnedOnAt = turnedOnAt
  }

  public func isOn(at now: Date) -> Bool {
    guard let turnedOnAt else { return false }
    return now.timeIntervalSince(turnedOnAt) < Self.lasts
  }

  /// On from `now`, for another 24 hours.
  public func turnedOn(at now: Date) -> DeveloperMode { DeveloperMode(turnedOnAt: now) }

  public func turnedOff() -> DeveloperMode { DeveloperMode() }
}
