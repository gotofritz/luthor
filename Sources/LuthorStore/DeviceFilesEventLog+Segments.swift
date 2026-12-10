import Foundation
import LuthorDomain

// Segments: a device's file, sealed at a size into numbered files that are never written again. What is sealed
// has the same bytes for ever, so it is synced once, and a reader's cursor into it stays right. Split from the type
// (SwiftLint file_length).
extension DeviceFilesEventLog {
  /// The sign between a device's name and a segment's number. A device's file name never holds it
  /// (`fileName(for:)` turns anything but letters, digits, `.`, `_` and `-` into `-`), so no device's own file can
  /// be mistaken for a segment of another.
  static let segmentMark: Character = "+"

  /// The file name of segment `number` of a device: `events-mac+000001.jsonl`.
  public static func segmentName(for deviceID: DeviceID, number: Int) -> String {
    let digits = String(number)
    return stem(of: deviceID) + String(segmentMark) + String(repeating: "0", count: max(0, 6 - digits.count))
      + digits + suffix
  }

  /// Whether a file name is a sealed segment of a device log, not its open file.
  public static func isSegment(named name: String) -> Bool {
    segmentParts(of: name) != nil
  }

  /// The device's file stem (`events-mac`) and the segment's number, for a segment's name.
  static func segmentParts(of name: String) -> (stem: String, number: Int)? {
    guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return nil }
    let base = name.dropLast(suffix.count)
    guard let mark = base.lastIndex(of: segmentMark) else { return nil }
    let digits = base[base.index(after: mark)...]
    guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(digits) else {
      return nil
    }
    let stem = String(base[..<mark])
    guard stem.count > prefix.count else { return nil }
    return (stem, number)
  }

  /// The device a log file's name belongs to, as in `CompactionHandshake.token(for:)`: the same for its open
  /// file and its segments. `nil` for a name that is not a device log.
  static func token(ofLogNamed name: String) -> String? {
    guard isDeviceLog(named: name) else { return nil }
    if let parts = segmentParts(of: name) { return String(parts.stem.dropFirst(prefix.count)) }
    return String(name.dropFirst(prefix.count).dropLast(suffix.count))
  }

  /// Whether a file is this device's: its open file or one of its segments.
  func isOwn(_ name: String) -> Bool {
    name == ownFileName || Self.segmentParts(of: name)?.stem == Self.stem(of: deviceID)
  }

  /// Seals the open file as the next segment once it has reached `segmentBytes`: one rename, so no event is
  /// copied, cut or lost, and no reader sees a half-made segment. The next append starts a fresh file.
  func sealOwnFileIfFull() throws(EventLogError) {
    let open = directory.appendingPathComponent(ownFileName)
    guard FileManager.default.fileExists(atPath: open.path) else { return }
    let size: Int
    do {
      size = (try FileManager.default.attributesOfItem(atPath: open.path)[.size] as? NSNumber)?.intValue ?? 0
    } catch {
      throw .ioFailure("cannot look at \(open.path): \(error)")
    }
    guard size > 0, size >= segmentBytes else { return }
    let ownStem = Self.stem(of: deviceID)
    let next =
      try deviceLogNames().compactMap { name in
        Self.segmentParts(of: name).flatMap { $0.stem == ownStem ? $0.number : nil }
      }
      .max().map { $0 + 1 } ?? 1
    let sealed = directory.appendingPathComponent(Self.segmentName(for: deviceID, number: next))
    do {
      try FileManager.default.moveItem(at: open, to: sealed)
    } catch {
      throw .ioFailure("cannot seal \(open.path) as \(sealed.lastPathComponent): \(error)")
    }
  }

  /// The cursor's files, with an open file that was sealed since the cursor was made handed over to its segment: the
  /// bytes the cursor says were read are now the start of the lowest segment that does not yet have a cursor and
  /// that has them. Anything else that does not fit (a file shortened, replaced or gone) is left as it is, for
  /// the reader to give up on.
  func followingRotations(of cursor: LogCursor, among names: [String]) throws(EventLogError) -> [String: FileCursor] {
    var files = cursor.files
    for (name, old) in cursor.files where !Self.isSegment(named: name) && old.offset > 0 {
      if names.contains(name), try file(name).fits(old) { continue }
      let stem = String(name.dropLast(Self.suffix.count))
      let sealed = names.compactMap { name -> (String, Int)? in
        guard let parts = Self.segmentParts(of: name), parts.stem == stem, cursor.files[name] == nil else {
          return nil
        }
        return (name, parts.number)
      }.sorted { $0.1 < $1.1 }
      for (segment, _) in sealed where try file(segment).fits(old) {
        files[segment] = old
        files[name] = nil
        break
      }
    }
    return files
  }
}
