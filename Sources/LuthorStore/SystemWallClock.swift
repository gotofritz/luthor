import Foundation
import LuthorDomain

/// The time of day on this Mac, for the app. Tests inject a fixed clock instead.
public struct SystemWallClock: WallClock {
  public init() {}

  public func now() -> Timestamp {
    Timestamp(secondsSince1970: Int64(Date().timeIntervalSince1970.rounded(.down)))
  }
}

extension Commands {
  /// The commands the app uses: random IDs, and each event stamped with this Mac's time.
  public static func onThisMac(deviceID: DeviceID) -> Commands {
    Commands(deviceID: deviceID, ids: UUIDGenerator(), clock: SystemWallClock())
  }
}
