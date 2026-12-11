import Foundation

/// The record that a device was disconnected from the shared folder: who did it, when, and in which compaction.
/// The device never writes it; it is the file `retired-<device>.json`, written by the Mac that disconnected it.
public struct RetiredDevice: Equatable, Codable, Sendable {
  /// The device's file-name token, as in `events-<device>.jsonl`.
  public let device: String
  /// The token of the device that disconnected it.
  public let retiredBy: String
  public let retiredAt: String
  /// The ID of the compaction that folded the device's events into the log.
  public let compaction: String

  public init(device: String, retiredBy: String, retiredAt: String, compaction: String) {
    self.device = device
    self.retiredBy = retiredBy
    self.retiredAt = retiredAt
    self.compaction = compaction
  }
}

/// The records of the devices disconnected from a shared folder. A device with a record is not read and does not
/// write, until the record is forgotten (the device rejoins, or the user clears it from the list).
public struct RetiredDevices: Sendable {
  public let directory: URL

  public init(directory: URL) {
    self.directory = directory
  }

  static let prefix = "retired-"
  static let suffix = ".json"

  static func fileName(for token: String) -> String { prefix + token + suffix }

  /// The device a record's file name stands for, if the name is one.
  static func token(ofFileNamed name: String) -> String? {
    guard name.hasPrefix(prefix), name.hasSuffix(suffix), name.count > prefix.count + suffix.count else { return nil }
    return String(name.dropFirst(prefix.count).dropLast(suffix.count))
  }

  /// The devices with a record among these file names, from the names alone.
  static func tokens(in names: [String]) -> Set<String> {
    Set(names.compactMap(token(ofFileNamed:)))
  }

  /// Every readable record, by device. A record that cannot be read, or sits under another device's name, is skipped.
  public func all() throws(EventLogError) -> [RetiredDevice] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    let names: [String]
    do {
      names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    } catch {
      throw .ioFailure("cannot list \(directory.path): \(error)")
    }
    var records: [RetiredDevice] = []
    for token in names.compactMap(Self.token(ofFileNamed:)).sorted() {
      if let record = try record(for: token) { records.append(record) }
    }
    return records
  }

  /// The record of the device, or `nil` when it has none or the file cannot be read.
  public func record(for token: String) throws(EventLogError) -> RetiredDevice? {
    let url = directory.appendingPathComponent(Self.fileName(for: token))
    guard let data = FileManager.default.contents(atPath: url.path),
      let record = try? JSONDecoder().decode(RetiredDevice.self, from: data), record.device == token
    else { return nil }
    return record
  }

  /// Records that the device was disconnected.
  public func retire(_ device: RetiredDevice) throws(EventLogError) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    do {
      try PrivateFiles.createDirectory(at: directory)
      try PrivateFiles.writeFile(
        try encoder.encode(device), to: directory.appendingPathComponent(Self.fileName(for: device.device)))
    } catch {
      throw .ioFailure("cannot write the record of \(device.device): \(error)")
    }
  }

  /// Removes the record, so the device is read again and may write.
  public func forget(_ token: String) throws(EventLogError) {
    let url = directory.appendingPathComponent(Self.fileName(for: token))
    guard FileManager.default.fileExists(atPath: url.path) else { return }
    do {
      try FileManager.default.removeItem(at: url)
    } catch {
      throw .ioFailure("cannot remove \(url.path): \(error)")
    }
  }
}
