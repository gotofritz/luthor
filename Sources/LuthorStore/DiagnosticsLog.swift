import Foundation

#if canImport(Glibc)
  import Glibc
#elseif canImport(Darwin)
  import Darwin
#endif

/// A short text log of what went wrong (a backup that failed, a compaction that stopped, lines the log could not
/// read), for finding out why afterwards. It holds one line per message with the time, never the content of a
/// task, and lives on this Mac only, as a private file. When it passes `maxBytes` it is set aside as
/// `<name>.1`, replacing the older one, so two files at most are ever kept.
///
/// While Developer mode is on (`verbose`), `debug` lines are written too, marked `debug:`, and the file may grow to
/// `verboseMaxBytes` before it is set aside. They carry types, IDs, counts, sizes, file names and timings, never text.
public struct DiagnosticsLog: Sendable {
  public let fileURL: URL
  private let maxBytes: Int
  private let verboseMaxBytes: Int
  private let clock: @Sendable () -> Date
  private let verbose: @Sendable () -> Bool

  public init(
    fileURL: URL, maxBytes: Int = 512 * 1024, verboseMaxBytes: Int = 2 * 1024 * 1024,
    clock: @escaping @Sendable () -> Date = { Date() }, verbose: @escaping @Sendable () -> Bool = { false }
  ) {
    self.fileURL = fileURL
    self.maxBytes = maxBytes
    self.verboseMaxBytes = verboseMaxBytes
    self.clock = clock
    self.verbose = verbose
  }

  /// Whether `debug` lines are being written.
  public var isVerbose: Bool { verbose() }

  /// Appends the message as a `debug:` line, only while Developer mode is on; the message is not even built
  /// otherwise.
  public func debug(_ message: () -> String) {
    guard verbose() else { return }
    record("debug: " + message())
  }

  /// Appends the message. A failure to write it is dropped: the log exists to explain failures, and one more
  /// must not stop the action that was being reported.
  public func record(_ message: String) {
    let line = "\(ISO8601DateFormatter().string(from: clock())) \(Self.oneLine(message))\n"
    do {
      try rotateIfFull()
      try JSONLinesEventLog.appendBytes(Data(line.utf8), to: fileURL)
    } catch {
      return
    }
  }

  private static func oneLine(_ message: String) -> String {
    message.split(whereSeparator: \.isNewline).joined(separator: " ")
  }

  private func rotateIfFull() throws {
    let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
    guard let size = (attributes?[.size] as? NSNumber)?.intValue, size >= (verbose() ? verboseMaxBytes : maxBytes)
    else { return }
    let older = fileURL.appendingPathExtension("1")
    guard rename(fileURL.path, older.path) == 0 else {
      throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: older.path])
    }
    try PrivateFiles.restrict(older, to: PrivateFiles.fileMode)
  }
}
