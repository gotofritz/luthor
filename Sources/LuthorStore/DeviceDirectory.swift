import Foundation

/// A device that has files in the shared folder, as the Connected Devices list shows it.
public struct ConnectedDevice: Equatable, Identifiable, Sendable {
  public var id: String { token }
  /// The device's file-name token, as in `events-<device>.jsonl`.
  public let token: String
  /// Its open file, its sealed segments and any conflicted copies.
  public let files: Int
  public let bytes: Int
  /// Lines that are not blank in its files.
  public let events: Int
  /// When it last wrote: the time of its newest event, else the date of its newest file; `nil` if neither is known.
  public let lastActivity: Date?
  public let isThisDevice: Bool
}

/// Finds the devices that use a shared folder by looking at its files; nothing is kept apart from them.
public enum DeviceDirectory {
  /// The devices with files in the folder, by token. A retired device is not listed (`RetiredDevices` has it).
  public static func scan(directory: URL, thisDevice: String) throws(EventLogError) -> [ConnectedDevice] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    let names: [String]
    do {
      names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    } catch {
      throw .ioFailure("cannot list \(directory.path): \(error)")
    }
    let retired = RetiredDevices.tokens(in: names)
    var groups: [String: [String]] = [:]
    for name in names {
      guard let named = DeviceFilesEventLog.token(ofLogNamed: name) else { continue }
      // A conflicted copy is named "<device> (conflicted copy …)": a token never holds a space.
      let token = String(named.prefix { $0 != " " })
      if !retired.contains(token) { groups[token, default: []].append(name) }
    }
    var devices: [ConnectedDevice] = []
    for token in groups.keys.sorted() {
      devices.append(try device(token, files: groups[token] ?? [], in: directory, thisDevice: thisDevice))
    }
    return devices
  }

  private static func device(
    _ token: String, files: [String], in directory: URL, thisDevice: String
  ) throws(EventLogError) -> ConnectedDevice {
    var bytes = 0
    var events = 0
    var newest: Date?
    var lastWritten: Date?
    for name in files {
      let url = directory.appendingPathComponent(name)
      let text: String
      do {
        text = try String(contentsOf: url, encoding: .utf8)
      } catch {
        throw .ioFailure("cannot read \(url.path): \(error)")
      }
      bytes += text.utf8.count
      let lines = text.split(separator: "\n").filter { !$0.allSatisfy(\.isWhitespace) }
      events += lines.count
      if let last = lines.last, let written = writtenAt(of: last) { lastWritten = max(lastWritten ?? written, written) }
      if let modified = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date {
        newest = max(newest ?? modified, modified)
      }
    }
    return ConnectedDevice(
      token: token, files: files.count, bytes: bytes, events: events, lastActivity: lastWritten ?? newest,
      isThisDevice: token == thisDevice)
  }

  /// The `at` of an event line, if it has one.
  private static func writtenAt(of line: Substring) -> Date? {
    guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
      let text = object["at"] as? String, let stamp = TimestampText.timestamp(from: text)
    else { return nil }
    return Date(timeIntervalSince1970: TimeInterval(stamp.secondsSince1970))
  }

  /// Renames every file of the device (its open file, segments and conflicted copies) to `<name>.retired-<stamp>`,
  /// which no reader takes for a log. Nothing is deleted. Returns how many files were set aside.
  @discardableResult
  public static func setAsideFiles(of token: String, in directory: URL, stamp: String) throws(EventLogError) -> Int {
    guard FileManager.default.fileExists(atPath: directory.path) else { return 0 }
    var moved = 0
    do {
      for name in try FileManager.default.contentsOfDirectory(atPath: directory.path)
      where DeviceFilesEventLog.isDeviceLog(named: name) && DeviceFilesEventLog.isFile(named: name, ofDevice: token) {
        let from = directory.appendingPathComponent(name)
        let aside = directory.appendingPathComponent(name + ".retired-" + stamp)
        if FileManager.default.fileExists(atPath: aside.path) { try FileManager.default.removeItem(at: aside) }
        try FileManager.default.moveItem(at: from, to: aside)
        moved += 1
      }
    } catch {
      throw .ioFailure("cannot set the files of \(token) aside: \(error)")
    }
    return moved
  }
}
