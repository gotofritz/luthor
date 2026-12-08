import Foundation

extension JSONLinesEventLog {
  static func appendBytes(
    _ data: Data, to url: URL, startingOnAFreshLine: Bool = false
  ) throws(EventLogError) {
    do {
      try PrivateFiles.createDirectory(at: url.deletingLastPathComponent())
    } catch {
      throw .ioFailure("cannot create directory for \(url.path): \(error)")
    }
    let descriptor = open(url.path, O_RDWR | O_APPEND | O_CREAT, 0o600)
    guard descriptor >= 0 else { throw .ioFailure("cannot open \(url.path): errno \(errno)") }
    defer { close(descriptor) }
    var bytes = Array(data)
    if startingOnAFreshLine {
      var last: UInt8 = 0x0A
      let size = lseek(descriptor, 0, SEEK_END)
      if size > 0, pread(descriptor, &last, 1, size - 1) == 1, last != 0x0A { bytes.insert(0x0A, at: 0) }
    }
    let written = bytes.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
    guard written == bytes.count else {
      throw .ioFailure("short write to \(url.path): \(written) of \(bytes.count) bytes, errno \(errno)")
    }
    guard fsync(descriptor) == 0 else { throw .ioFailure("cannot flush \(url.path): errno \(errno)") }
  }
}
