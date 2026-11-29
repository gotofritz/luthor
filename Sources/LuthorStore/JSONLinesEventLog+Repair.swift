import Foundation
import LuthorDomain

extension JSONLinesEventLog {
  /// Moves every line that is not an event into `<file>.rejected` and rewrites the file without them. Lines of
  /// an unknown event type are not damaged and stay. Returns how many lines moved; a clean file is untouched.
  public func quarantineUnreadableLines() throws(EventLogError) -> Int {
    guard FileManager.default.fileExists(atPath: fileURL.path) else { return 0 }
    var kept: [Substring] = []
    var rejected: [Substring] = []
    for line in try readLines() where !line.allSatisfy(\.isWhitespace) {
      do {
        if let event = try EventLine.decodeIfKnown(String(line)), let acceptsDevice, !acceptsDevice(event.deviceID) {
          throw EventLogError.unreadableLine(0)
        }
        kept.append(line)
      } catch {
        rejected.append(line)
      }
    }
    guard !rejected.isEmpty else { return 0 }
    let rejectedURL = fileURL.appendingPathExtension("rejected")
    try JSONLinesEventLog.appendText(rejected.map { String($0) + "\n" }.joined(), to: rejectedURL)
    do {
      try kept.map { String($0) + "\n" }.joined().write(to: fileURL, atomically: true, encoding: .utf8)
    } catch {
      throw .ioFailure("cannot rewrite \(fileURL.path): \(error)")
    }
    return rejected.count
  }
}
