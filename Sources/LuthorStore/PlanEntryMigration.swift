import Foundation
import LuthorDomain

/// One-off, for the change that made the planned day an entry: appends, to the log, an entry that carries the planned
/// day of every open task that has none (`Commands.addPlanEntries`). It backs every log file up first and writes
/// nothing when run again. Delete it, its test and `scripts/migrate-plan-entries.sh` once the user has run it.
public enum PlanEntryMigration {
  public enum Failure: Error {
    case notFound(String)
    /// A backup of an earlier run is in the way, or the copy differs from the file.
    case backup(String)
  }

  public struct Outcome: Equatable {
    /// The titles of the tasks that were given an entry.
    public let tasks: [String]
    /// The backups made.
    public let backups: [URL]
  }

  /// The log at `url` (a file, or a shared folder of device files) gets the entries, appended as `deviceID`. With
  /// `apply` false nothing is written and the outcome says what would be.
  public static func run(at url: URL, deviceID: DeviceID, apply: Bool) throws -> Outcome {
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
      throw Failure.notFound(url.path)
    }
    let log: any EventLog =
      isDirectory.boolValue
      ? DeviceFilesEventLog(directory: url, deviceID: deviceID) : JSONLinesEventLog(fileURL: url)
    let events = try log.readAll()
    let added = Commands.onThisMac(deviceID: deviceID).addPlanEntries(log: events)
    let state = LibraryState.replay(events)
    let titles = added.compactMap { event -> String? in
      guard case .entrySet(let entry) = event.payload else { return nil }
      return state.items(withIDPrefix: entry.taskID.rawValue).first { $0.id == entry.taskID }?.title
    }
    guard apply, !added.isEmpty else { return Outcome(tasks: titles, backups: []) }
    let backups = try backUp(isDirectory.boolValue ? files(in: url) : [url])
    try log.append(added)
    return Outcome(tasks: titles, backups: backups)
  }

  private static func files(in folder: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
      .filter { DeviceFilesEventLog.isDeviceLog(named: $0) }
      .map { folder.appendingPathComponent($0) }
  }

  /// Copies each file to `<file>.pre-plan-entries`, which must not exist yet and must equal the file.
  private static func backUp(_ files: [URL]) throws -> [URL] {
    let pairs = files.map { ($0, URL(fileURLWithPath: $0.path + ".pre-plan-entries")) }
    for (_, backup) in pairs where FileManager.default.fileExists(atPath: backup.path) {
      throw Failure.backup("\(backup.path) exists already; move it away first")
    }
    for (file, backup) in pairs {
      try PrivateFiles.copy(from: file, to: backup)
      guard FileManager.default.contentsEqual(atPath: file.path, andPath: backup.path) else {
        throw Failure.backup("the backup of \(file.path) differs from it; nothing was changed")
      }
    }
    return pairs.map(\.1)
  }
}
