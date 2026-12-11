import Foundation
import LuthorDomain

#if canImport(Glibc)
  import Glibc
#elseif canImport(Darwin)
  import Darwin
#endif

/// Where the app finds the event log, and what it calls this device.
public struct LuthorConfiguration: Equatable, Sendable {
  public let logURL: URL
  /// A folder shared between devices (`LUTHOR_SYNC_DIR`), such as one the Dropbox app syncs. When set, the
  /// log lives there, one file per device, and `logURL` is not used.
  public let syncDirectory: URL?
  public let deviceID: DeviceID
  /// Where failures are recorded: always on this Mac (`~/.luthor/diagnostics.log`), never in a shared folder.
  public let diagnosticsURL: URL
  /// Where the saved state is kept: always on this Mac (`~/.luthor/state-snapshot.json`), never in a shared folder.
  public let snapshotURL: URL

  /// `hostName` and `machineID` name the device in a shared folder when `LUTHOR_DEVICE_ID` does not: two
  /// devices must never write the same file, and two Macs can share a host name, so the name ends with the
  /// start of the machine ID. The host name can change (a Mac renames itself on a network clash), so the app keeps
  /// the name it first made and passes it back as `savedDeviceName`, which wins over both. `storage`, the place the user chose, applies unless the environment sets the
  /// location itself.
  public init(
    environment: [String: String], home: URL, hostName: String = LuthorConfiguration.systemHostName(),
    machineID: String? = nil, savedDeviceName: String? = nil, storage: LogStorage? = nil
  ) {
    var environment = environment
    if let storage, !Self.environmentSetsLocation(environment) {
      environment.merge(storage.settings) { _, chosen in chosen }
    }
    if let path = environment["LUTHOR_LOG"], !path.isEmpty {
      logURL = URL(fileURLWithPath: path)
    } else {
      logURL = Self.defaultLogURL(home: home)
    }
    diagnosticsURL = home.appendingPathComponent(".luthor/diagnostics.log")
    snapshotURL = home.appendingPathComponent(".luthor/state-snapshot.json")
    let shared = environment["LUTHOR_SYNC_DIR"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
    syncDirectory = shared
    let named = environment["LUTHOR_DEVICE_ID"].flatMap { $0.isEmpty ? nil : $0 }
    let saved = savedDeviceName.flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 }
    deviceID = DeviceID(
      named ?? (shared == nil ? "local" : saved ?? Self.sharedName(host: hostName, machineID: machineID)))
  }

  /// The host name and the first eight characters of the machine ID, joined by a dash; whichever is missing
  /// is left out, and with neither the device is "local".
  private static func sharedName(host: String, machineID: String?) -> String {
    let name = [host, String((machineID ?? "").prefix(8))].filter { !$0.isEmpty }.joined(separator: "-")
    return name.isEmpty ? "local" : name
  }

  /// `~/.luthor/events.jsonl`.
  public static func defaultLogURL(home: URL) -> URL {
    home.appendingPathComponent(".luthor/events.jsonl")
  }

  /// Whether `LUTHOR_LOG` or `LUTHOR_SYNC_DIR` is set, which then wins over the place the user chose.
  public static func environmentSetsLocation(_ environment: [String: String]) -> Bool {
    ["LUTHOR_LOG", "LUTHOR_SYNC_DIR"].contains { !(environment[$0] ?? "").isEmpty }
  }

  /// The file, or the shared folder, the log lives in.
  public var location: URL { syncDirectory ?? logURL }

  /// The log to read and append to.
  public func makeEventLog() -> any EventLog {
    guard let syncDirectory else { return JSONLinesEventLog(fileURL: logURL) }
    return PausableEventLog(
      DeviceFilesEventLog(directory: syncDirectory, deviceID: deviceID),
      handshake: CompactionHandshake(directory: syncDirectory, deviceID: deviceID),
      retired: RetiredDevices(directory: syncDirectory))
  }

  /// The log of what went wrong, for Settings and for finding out why afterwards.
  /// `verbose` tells whether Developer mode is on, asked at each line.
  public func makeDiagnosticsLog(verbose: @escaping @Sendable () -> Bool = { false }) -> DiagnosticsLog {
    DiagnosticsLog(fileURL: diagnosticsURL, verbose: verbose)
  }

  /// The file the state is saved in, for this log as this device reads it; a snapshot of another log or device is not
  /// taken for this one's.
  public func makeSnapshotFile(interval: Int = StateSnapshotFile.defaultInterval) -> StateSnapshotFile {
    StateSnapshotFile(url: snapshotURL, location: "\(location.path)|\(deviceID.rawValue)", interval: interval)
  }

  /// The handshake that coordinates a compaction with the other devices; `nil` for a log on this Mac only.
  public func makeCompactionHandshake() -> CompactionHandshake? {
    syncDirectory.map { CompactionHandshake(directory: $0, deviceID: deviceID) }
  }

  /// The records of disconnected devices; `nil` for a log on this Mac only.
  public func makeRetiredDevices() -> RetiredDevices? {
    syncDirectory.map { RetiredDevices(directory: $0) }
  }

  /// Notices changes to the log made by someone else: another process, or the sync service.
  public func makeChangeMonitor() -> FileChangeMonitor {
    if let syncDirectory { return FileChangeMonitor(directoryURL: syncDirectory) }
    return FileChangeMonitor(fileURL: logURL)
  }

  /// This Mac's host name, read without a network lookup, which can stall when offline.
  public static func systemHostName() -> String {
    let capacity = 256
    var buffer = [CChar](repeating: 0, count: capacity)
    guard gethostname(&buffer, capacity) == 0 else { return "" }
    return String(bytes: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, encoding: .utf8) ?? ""
  }
}
