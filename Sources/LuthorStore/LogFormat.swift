import Foundation

/// The version of the log format, kept in a marker file (`format-version`) in the folder of the log files, so an
/// older build never writes to a log that a newer build has moved on from.
///
/// The format is additive (see AGENTS.md), so a build can read any log; the marker is for a change an older build
/// must not write alongside. Raising `current` is a breaking change to the format: it needs the migration,
/// backup and `!` commit that AGENTS.md asks for. A build that finds a higher number than its own refuses to
/// append and says so; it still reads. Every build that writes raises a lower or missing marker to its own
/// version, and never lowers one.
public enum LogFormat {
  /// The version this build reads and writes.
  public static let current = 1
  /// The marker's name, in the folder that holds the log files.
  public static let markerFileName = "format-version"

  /// Throws `newerFormat` if the folder's marker is above `current`, `ioFailure` if it cannot be read as a
  /// version number. Returns the version found, 0 when there is no marker. Reads one small file.
  static func check(folder: URL) throws(EventLogError) -> Int {
    let marker = folder.appendingPathComponent(markerFileName)
    guard FileManager.default.fileExists(atPath: marker.path) else { return 0 }
    let text: String
    do {
      text = try String(contentsOf: marker, encoding: .utf8)
    } catch {
      throw .ioFailure("cannot read \(marker.path): \(error)")
    }
    guard let found = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)), found >= 0 else {
      throw .ioFailure(
        "\(marker.path) does not hold a format version. It says: \(text.prefix(40)). Nothing was written.")
    }
    if found > current { throw .newerFormat(found: found, supported: current) }
    return found
  }

  /// Writes this build's version into the folder's marker when the marker holds a lower one.
  static func stamp(folder: URL, found: Int) throws(EventLogError) {
    guard found < current else { return }
    do {
      try PrivateFiles.writeFile(Data("\(current)\n".utf8), to: folder.appendingPathComponent(markerFileName))
    } catch {
      throw .ioFailure("cannot write the format marker in \(folder.path): \(error)")
    }
  }

  /// What to tell the user when `newerFormat` stops a write.
  public static func describe(found: Int, supported: Int) -> String {
    "This log was written by a newer version of Luthor (log format \(found); this version understands "
      + "\(supported)). Update Luthor to make changes. Nothing was written."
  }
}
