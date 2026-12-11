import Foundation
import LuthorDomain

/// The event log of a folder shared by several devices, such as one synced by the Dropbox app.
///
/// Each device appends only to its own file, `events-<device>.jsonl`, so two devices never write the same
/// file and the sync service never has a conflict to resolve. Once that file reaches `segmentBytes`, the next
/// append seals it as a segment, `events-<device>+000001.jsonl`, and begins a fresh one; a sealed segment is
/// never written again (see `DeviceFilesEventLog+Segments.swift`). Reading merges every device's files, segments
/// included; replay orders and de-duplicates the events, so it does not matter in what order the files arrive.
public struct DeviceFilesEventLog: EventLog, Sendable {
  public let directory: URL
  public let deviceID: DeviceID
  /// The size at which this device's file is sealed as a segment and a fresh one begun.
  public let segmentBytes: Int

  public static let defaultSegmentBytes = 1024 * 1024

  public init(directory: URL, deviceID: DeviceID, segmentBytes: Int = DeviceFilesEventLog.defaultSegmentBytes) {
    self.directory = directory
    self.deviceID = deviceID
    self.segmentBytes = segmentBytes
  }

  /// The file name of the device's own log: anything outside letters, digits, `.`, `_` and `-` becomes `-`.
  public static func fileName(for deviceID: DeviceID) -> String {
    let safe = deviceID.rawValue.unicodeScalars.map { scalar in
      scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || "._-".unicodeScalars.contains(scalar))
        ? Character(scalar) : "-"
    }
    return prefix + String(safe) + suffix
  }

  /// Whether a file name belongs to a device log, its open file or a sealed segment. A conflict copy the sync service might make of one still
  /// does, and reading it is harmless: replay applies each event once.
  public static func isDeviceLog(named name: String) -> Bool {
    name.hasPrefix(prefix) && name.hasSuffix(suffix)
  }

  static let prefix = "events-"
  static let suffix = ".jsonl"

  var ownFileName: String { Self.fileName(for: deviceID) }

  /// Every device's events, the files in name order. A missing folder is an empty log. Another device's
  /// half-synced last line is skipped; any other unreadable line is an error.
  public func readAll() throws(EventLogError) -> [EventEnvelope] {
    var events: [EventEnvelope] = []
    for name in try deviceLogNames() {
      events += try file(name).readAll(skippingIncompleteTail: !isOwn(name))
    }
    return events
  }

  /// Like `readAll`, but every damaged line is reported with its file and line instead of being an error.
  public func readReportingProblems() throws(EventLogError) -> LogReading {
    var reading = LogReading(cursor: LogCursor())
    for name in try deviceLogNames() {
      let part = try file(name).readReportingProblems(skippingIncompleteTail: !isOwn(name))
      reading.events += part.events
      reading.problems += part.problems
      reading.cursor?.files[name] = part.cursor?.files[name]
    }
    return reading
  }

  /// What the files gained since `cursor`, a new device's file whole; `nil` if a file the cursor knows has gone,
  /// shrunk or been replaced.
  public func readIncrement(since cursor: LogCursor) throws(EventLogError) -> LogReading? {
    let names = try deviceLogNames()
    let known = try followingRotations(of: cursor, among: names)
    guard known.keys.allSatisfy(names.contains) else { return nil }
    var reading = LogReading(cursor: LogCursor())
    for name in names {
      guard let (part, next) = try file(name).readIncrement(from: known[name] ?? FileCursor()) else {
        return nil
      }
      reading.events += part.events
      reading.problems += part.problems
      reading.cursor?.files[name] = next
    }
    return reading
  }

  /// The names, sizes and dates of every device's file; `nil` if any cannot be told.
  public func changeToken() -> String? {
    guard let names = try? deviceLogNames() else { return nil }
    var parts: [String] = []
    for name in names {
      guard let token = file(name).changeToken() else { return nil }
      parts.append("\(name):\(token)")
    }
    return parts.joined(separator: ",")
  }

  /// Repairs this device's own files only (the open one and its sealed segments); another device's files are
  /// theirs to repair.
  public func quarantineUnreadableLines() throws(EventLogError) -> Int {
    var moved = 0
    for name in try deviceLogNames() where isOwn(name) {
      moved += try file(name).quarantineUnreadableLines()
    }
    return moved
  }

  /// The file of one device log, which refuses a line whose device does not belong to it: the file's own
  /// name, a segment of it, a conflict copy of it ("events-mac (conflicted copy).jsonl"), or a Home Folder log moved in. Device IDs that sanitise to the
  /// same name share a file, and stay apart by the device on each event.
  func file(_ name: String) -> JSONLinesEventLog {
    var log = JSONLinesEventLog(fileURL: directory.appendingPathComponent(name))
    log.acceptsDevice = {
      $0 == Self.homeFolderDevice || Self.fileName(for: $0) == name || name.hasPrefix(Self.stem(of: $0) + " ")
        || Self.segmentParts(of: name)?.stem == Self.stem(of: $0)
    }
    return log
  }

  /// The device of a Home Folder log. Moving that log into the shared folder copies it into this device's file
  /// as it is, so its events keep this device, which no file name matches.
  static let homeFolderDevice = DeviceID("local")

  static func stem(of deviceID: DeviceID) -> String {
    String(fileName(for: deviceID).dropLast(suffix.count))
  }

  /// Whether a log file belongs to the device with this token: its open file, a segment of it, or a conflict copy of it.
  static func isFile(named name: String, ofDevice token: String) -> Bool {
    let stem = prefix + token
    return name == stem + suffix || name.hasPrefix(stem + " ") || segmentParts(of: name)?.stem == stem
  }

  /// The device logs in the folder, in name order, leaving out those of a device that was disconnected
  /// (`RetiredDevices`).
  func deviceLogNames() throws(EventLogError) -> [String] {
    do {
      guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
      let all = try FileManager.default.contentsOfDirectory(atPath: directory.path)
      let retired = RetiredDevices.tokens(in: all)
      return all.filter(Self.isDeviceLog(named:)).filter { name in
        !retired.contains { Self.isFile(named: name, ofDevice: $0) }
      }.sorted()
    } catch {
      throw .ioFailure("cannot list \(directory.path): \(error)")
    }
  }

  /// Appends to this device's own file only, sealing it first if it has reached `segmentBytes`.
  public func append(_ events: [EventEnvelope]) throws(EventLogError) {
    guard !events.isEmpty else { return }
    try sealOwnFileIfFull()
    try JSONLinesEventLog(fileURL: directory.appendingPathComponent(ownFileName)).append(events)
  }
}
