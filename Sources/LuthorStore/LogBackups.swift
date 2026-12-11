import Foundation
import LuthorDomain

/// How often the log is backed up on its own, and how many backups are kept.
public struct BackupPolicy: Equatable, Sendable {
  /// A backup is made when the last automatic one of this device is at least this many seconds old.
  public var interval: TimeInterval
  /// The automatic backups of this device kept, newest first.
  public var keepAutomatic: Int
  /// The backups a compaction made that are kept, newest first.
  public var keepCompactions: Int

  public init(interval: TimeInterval = 86_400, keepAutomatic: Int = 14, keepCompactions: Int = 5) {
    self.interval = interval
    self.keepAutomatic = keepAutomatic
    self.keepCompactions = keepCompactions
  }

  public static let standard = BackupPolicy()
}

/// Backups of the log files, in a `backups` folder next to the log: `auto-<stamp>@<device>` made once a day while
/// the app is used, and `compact-<stamp>` made by a compaction. Old ones are pruned. In a shared folder each
/// device backs up every file there and prunes only its own backups, so none removes what another may need.
public enum LogBackups {
  /// Backs up the log when this device's last automatic backup is old enough, and returns the folder made, or
  /// `nil` when none was due or there is no log yet.
  @discardableResult
  public static func backUpIfDue(
    configuration: LuthorConfiguration, now: Date, stamp: String, policy: BackupPolicy = .standard
  ) throws(EventLogError) -> URL? {
    let files = try configuration.logFiles()
    guard !files.isEmpty else { return nil }
    let own = try ownAutomaticBackups(configuration)
    if let newest = own.compactMap({ modified($0) }).max(), now.timeIntervalSince(newest) < policy.interval {
      return nil
    }
    let backup = configuration.backupsFolder.appendingPathComponent(
      "auto-\(stamp)@\(configuration.deviceToken)")
    do {
      try PrivateFiles.createDirectory(at: backup)
      for file in files {
        try PrivateFiles.copy(from: file, to: backup.appendingPathComponent(file.lastPathComponent))
      }
    } catch {
      throw .ioFailure("cannot back up the log to \(backup.path): \(error)")
    }
    return backup
  }

  /// Backs up the log files into `migrate-<stamp>` before the old data is migrated, and returns the folder. Unlike the
  /// automatic and compaction backups it is never pruned. Throws, making nothing, when there is no log.
  @discardableResult
  public static func backUpBeforeMigration(
    configuration: LuthorConfiguration, stamp: String
  ) throws(EventLogError) -> URL {
    let files = try configuration.logFiles()
    guard !files.isEmpty else { throw .ioFailure("there is no log to back up") }
    let backup = configuration.backupsFolder.appendingPathComponent("migrate-\(stamp)")
    do {
      try PrivateFiles.createDirectory(at: backup)
      for file in files {
        try PrivateFiles.copy(from: file, to: backup.appendingPathComponent(file.lastPathComponent))
      }
    } catch {
      throw .ioFailure("cannot back up the log to \(backup.path): \(error)")
    }
    return backup
  }

  /// Removes the backups past what the policy keeps; returns how many were removed. Only this device's
  /// automatic backups and the compaction backups count, and nothing else in the folder is touched.
  @discardableResult
  public static func prune(
    configuration: LuthorConfiguration, policy: BackupPolicy = .standard
  ) throws(EventLogError) -> Int {
    let own = try ownAutomaticBackups(configuration)
    let compactions = try names(in: configuration.backupsFolder).filter { $0.hasPrefix("compact-") }
    var removed = 0
    for (names, keep) in [(own.map(\.lastPathComponent), policy.keepAutomatic), (compactions, policy.keepCompactions)] {
      for name in names.sorted().dropLast(max(keep, 0)) {
        let folder = configuration.backupsFolder.appendingPathComponent(name)
        do {
          try FileManager.default.removeItem(at: folder)
        } catch {
          throw .ioFailure("cannot remove the old backup \(folder.path): \(error)")
        }
        removed += 1
      }
    }
    return removed
  }

  /// What the app runs when it opens a log: makes what an older build left readable by others private, backs
  /// up if due, and prunes. A failure is recorded in `diagnostics` and thrown.
  public static func maintain(
    configuration: LuthorConfiguration, now: Date, stamp: String, policy: BackupPolicy = .standard,
    diagnostics: DiagnosticsLog? = nil
  ) throws(EventLogError) {
    do {
      try makePrivate(configuration)
      if let made = try backUpIfDue(configuration: configuration, now: now, stamp: stamp, policy: policy) {
        diagnostics?.record("backup made: \(made.path)")
      }
      let removed = try prune(configuration: configuration, policy: policy)
      if removed > 0 { diagnostics?.record("pruned \(removed) old backups") }
    } catch {
      diagnostics?.record("backup failed: \(error)")
      throw error
    }
  }

  /// Log files, the backups folder and everything in it: files `0600`, folders `0700`.
  private static func makePrivate(_ configuration: LuthorConfiguration) throws(EventLogError) {
    do {
      for file in try configuration.logFiles() { try PrivateFiles.restrict(file, to: PrivateFiles.fileMode) }
      try restrictTree(at: configuration.backupsFolder)
    } catch let error as EventLogError {
      throw error
    } catch {
      throw .ioFailure("cannot make the log and its backups private: \(error)")
    }
  }

  private static func restrictTree(at folder: URL) throws {
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue
    else { return }
    try PrivateFiles.restrict(folder, to: PrivateFiles.directoryMode)
    for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
      let item = folder.appendingPathComponent(name)
      var itemIsDirectory: ObjCBool = false
      FileManager.default.fileExists(atPath: item.path, isDirectory: &itemIsDirectory)
      if itemIsDirectory.boolValue {
        try restrictTree(at: item)
      } else {
        try PrivateFiles.restrict(item, to: PrivateFiles.fileMode)
      }
    }
  }

  private static func ownAutomaticBackups(_ configuration: LuthorConfiguration) throws(EventLogError) -> [URL] {
    let suffix = "@" + configuration.deviceToken
    return try names(in: configuration.backupsFolder)
      .filter { $0.hasPrefix("auto-") && $0.hasSuffix(suffix) }
      .map { configuration.backupsFolder.appendingPathComponent($0) }
  }

  private static func names(in folder: URL) throws(EventLogError) -> [String] {
    guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
    do {
      return try FileManager.default.contentsOfDirectory(atPath: folder.path)
    } catch {
      throw .ioFailure("cannot list \(folder.path): \(error)")
    }
  }

  private static func modified(_ url: URL) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
  }
}

extension LuthorConfiguration {
  /// The folder the log files are in: the shared folder, or the one holding the log file.
  var logFolder: URL { syncDirectory ?? logURL.deletingLastPathComponent() }

  /// Where backups go, next to the log.
  var backupsFolder: URL { logFolder.appendingPathComponent("backups") }

  /// This device's name as it appears in the names of its files and backups.
  var deviceToken: String { CompactionHandshake.token(for: deviceID) }

  /// The log files now there: the one log file, or each device's file of the shared folder.
  func logFiles() throws(EventLogError) -> [URL] {
    guard syncDirectory != nil else {
      return FileManager.default.fileExists(atPath: logURL.path) ? [logURL] : []
    }
    do {
      return try FileManager.default.contentsOfDirectory(atPath: logFolder.path)
        .filter(DeviceFilesEventLog.isDeviceLog(named:)).sorted().map { logFolder.appendingPathComponent($0) }
    } catch {
      throw .ioFailure("cannot list \(logFolder.path): \(error)")
    }
  }
}
