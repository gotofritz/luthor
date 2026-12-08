import Foundation
import LuthorDomain

extension JSONLinesEventLog {
  /// Moves every line that is not an event into `<file>.rejected` and rewrites the file without them. Lines of
  /// an unknown event type are not damaged and stay. Returns how many lines moved; a clean file is untouched.
  public func quarantineUnreadableLines() throws(EventLogError) -> Int {
    guard FileManager.default.fileExists(atPath: fileURL.path) else { return 0 }
    try checkSize()
    let data: Data
    do {
      data = try Data(contentsOf: fileURL)
    } catch {
      throw .ioFailure("cannot read \(fileURL.path): \(error)")
    }
    // Bytes, not text: a line that is not valid UTF-8 is a damaged line to move, not a reason to refuse the file.
    var kept = Data()
    var rejected = Data()
    var rejectedCount = 0
    for line in data.split(separator: 0x0A, omittingEmptySubsequences: false)
    where !line.allSatisfy({ $0 == 0x20 || $0 == 0x09 || $0 == 0x0D }) {
      if isDamaged(line) {
        rejected.append(contentsOf: line)
        rejected.append(0x0A)
        rejectedCount += 1
      } else {
        kept.append(contentsOf: line)
        kept.append(0x0A)
      }
    }
    guard rejectedCount > 0 else { return 0 }
    let rejectedURL = fileURL.appendingPathExtension("rejected")
    try JSONLinesEventLog.appendBytes(rejected, to: rejectedURL)
    do {
      try PrivateFiles.writeFile(kept, to: fileURL)
    } catch {
      throw .ioFailure("cannot rewrite \(fileURL.path): \(error)")
    }
    return rejectedCount
  }

  /// Whether a line is not an event this build can read, or not one this file may hold.
  private func isDamaged(_ line: Data.SubSequence) -> Bool {
    guard let text = String(bytes: line, encoding: .utf8) else { return true }
    do {
      guard let event = try EventLine.decodeIfKnown(text) else { return false }
      return acceptsDevice.map { !$0(event.deviceID) } ?? false
    } catch {
      return true
    }
  }
}
