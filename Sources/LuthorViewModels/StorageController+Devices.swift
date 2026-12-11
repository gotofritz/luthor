import Foundation
import LuthorDomain
import LuthorStore

/// Connected Devices (Settings → This Mac): the Macs that use the shared folder, disconnecting one, and what this Mac
/// does when another has disconnected it. A disconnect is a compaction that names the devices to retire; the request,
/// the answers and the waiting are the compaction's own.
extension StorageController {
  /// A device that wrote within this many days must be named in full before it is disconnected.
  public static let recentDays = 30

  static let retiredMessage =
    "This Mac was disconnected from the shared log. Rejoin or start fresh first."

  /// Looks at the folder again: the devices in it and the records of disconnected ones. It reads the log files to
  /// count their events, so the list asks for it when it is shown and after what it does, not on every change.
  public func refreshDevices() {
    guard let sharedFolder else {
      devices = []
      retiredDevices = []
      thisDeviceRetirement = nil
      return
    }
    do {
      devices = try DeviceDirectory.scan(directory: sharedFolder, thisDevice: token)
      retiredDevices = try RetiredDevices(directory: sharedFolder).all()
    } catch {
      devicesMessage = Self.describe(error)
    }
    refreshRetirement()
  }

  /// Looks for the record that another Mac disconnected this one. Cheap, so it is done on every change.
  public func refreshRetirement() {
    guard let sharedFolder else {
      thisDeviceRetirement = nil
      return
    }
    do {
      thisDeviceRetirement = try RetiredDevices(directory: sharedFolder).record(for: token)
    } catch {
      devicesMessage = Self.describe(error)
    }
  }

  /// Whether the device wrote recently (or when it did cannot be told), so that disconnecting it needs its name typed.
  public func requiresConfirmation(toDisconnect device: String) -> Bool {
    guard let last = devices.first(where: { $0.token == device })?.lastActivity else { return true }
    return currentTime().timeIntervalSince(last) < Double(Self.recentDays) * 86_400
  }

  /// Asks the other Macs to stop writing so that the log can be rebuilt without `device`. This Mac cannot be
  /// disconnected here, and a device that wrote recently is disconnected only once its name is typed in full.
  public func disconnect(_ device: String, typedName: String = "") {
    guard validateDisconnect(of: device) else { return }
    if requiresConfirmation(toDisconnect: device) && typedName != device {
      compactionMessage = "\(device) wrote recently. Type its name to disconnect it."
      return
    }
    beginDisconnect(of: device)
  }

  /// Goes ahead with a disconnect that the device declined: asks and rebuilds the log at once, not waiting for
  /// any Mac to answer.
  public func forceDisconnect(_ device: String) {
    guard validateDisconnect(of: device) else { return }
    beginDisconnect(of: device)
    guard case .ready = compactionProgress else {
      if case .waiting = compactionProgress { finishCompaction(force: true) }
      return
    }
    finishCompaction(force: true)
  }

  /// Says no to the request that disconnects this Mac, which then ends and lets every Mac write again.
  public func stayConnected() {
    guard let handshake, let notice = disconnectNotice else { return }
    do {
      try handshake.cancel(notice)
      disconnectNotice = nil
      compactionProgress = .idle
    } catch {
      compactionMessage = Self.describe(error)
    }
  }

  /// Takes a disconnected device off the list; if it had files left they are read again.
  public func forget(_ device: String) {
    guard let sharedFolder else { return }
    do {
      try RetiredDevices(directory: sharedFolder).forget(device)
      devicesMessage = nil
    } catch {
      devicesMessage = Self.describe(error)
    }
    refreshDevices()
  }

  /// This Mac was disconnected and chooses to take part again: its files are read once more, so what it wrote
  /// meanwhile merges with the log, whose newer events win where they overlap.
  public func rejoin() {
    forget(token)
  }

  /// This Mac was disconnected and starts again as a new device: its own files are set aside, not deleted, and
  /// `startedFresh` lets the app give it a new identity and open the folder.
  public func startFresh() {
    guard let sharedFolder, thisDeviceRetirement != nil else { return }
    do {
      try DeviceDirectory.setAsideFiles(of: token, in: sharedFolder, stamp: asideStamp())
    } catch {
      devicesMessage = Self.describe(error)
      return
    }
    startedFresh?()
    refreshDevices()
  }

  /// Tells that a request this Mac made ended without being finished: another Mac stayed connected, or it ran out.
  func noticeEndOfOwnRequest(_ handshake: CompactionHandshake) throws(EventLogError) {
    guard let own = ownRequest else { return }
    ownRequest = nil
    if let who = try handshake.cancellation(of: own.id), who != handshake.token, let device = own.retiring.first {
      declinedDisconnect = device
      compactionMessage = "\(who) chose to stay connected. Disconnect Anyway goes ahead without it."
    }
  }

  var token: String { CompactionHandshake.token(for: deviceID) }

  private func validateDisconnect(of device: String) -> Bool {
    guard handshake != nil, disconnection != nil, sharedFolder != nil else {
      compactionMessage = "Only a shared folder has devices to disconnect."
      return false
    }
    guard thisDeviceRetirement == nil else {
      compactionMessage = Self.retiredMessage
      return false
    }
    guard device != token else {
      compactionMessage = "This Mac cannot disconnect itself."
      return false
    }
    return true
  }

  private func beginDisconnect(of device: String) {
    guard let handshake else { return }
    do {
      if try handshake.openRequest() != nil {
        compactionMessage = "Another compaction is under way. Wait for it, or cancel it."
        return
      }
      ownRequest = try handshake.request(id: makeID(), at: now(), retiring: [device])
      declinedDisconnect = nil
      compactionMessage = nil
    } catch {
      compactionMessage = Self.describe(error)
    }
    refreshCompaction()
  }

  private func currentTime() -> Date {
    ISO8601DateFormatter().date(from: now()) ?? Date()
  }

  private func asideStamp() -> String {
    let digits = now().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    return digits.isEmpty ? makeID() : digits
  }
}
