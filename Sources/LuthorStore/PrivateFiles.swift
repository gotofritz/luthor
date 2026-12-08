import Foundation

#if canImport(Glibc)
  import Glibc
#elseif canImport(Darwin)
  import Darwin
#endif

/// Makes the files and folders the store writes readable by this user only: the log is the whole task history,
/// and a backup is a full copy of it. Directories are `0700` and files `0600`, whatever the umask says.
enum PrivateFiles {
  static let directoryMode: mode_t = 0o700
  static let fileMode: mode_t = 0o600

  /// Creates the directory and any missing ones above it, each private. A directory already there is left as it
  /// is: it may be the user's own (the home folder, the Dropbox folder).
  static func createDirectory(at url: URL) throws {
    let files = FileManager.default
    var isDirectory: ObjCBool = false
    if files.fileExists(atPath: url.path, isDirectory: &isDirectory) {
      if isDirectory.boolValue { return }
      throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: url.path])
    }
    let parent = url.deletingLastPathComponent()
    if parent.path != url.path { try createDirectory(at: parent) }
    do {
      try files.createDirectory(at: url, withIntermediateDirectories: false)
    } catch {
      var nowThere: ObjCBool = false  // Another process may have made it meanwhile.
      guard files.fileExists(atPath: url.path, isDirectory: &nowThere), nowThere.boolValue else { throw error }
    }
    try restrict(url, to: directoryMode)
  }

  /// Writes the data to a private file beside `url`, flushes it and renames it over `url`, so a reader never
  /// sees half a file and the file is never readable by others, not even for a moment.
  static func writeFile(_ data: Data, to url: URL) throws {
    let temporary = url.deletingLastPathComponent().appendingPathComponent(
      ".\(url.lastPathComponent).\(UUID().uuidString).tmp")
    let descriptor = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL, fileMode)
    guard descriptor >= 0 else { throw failure("cannot create", temporary) }
    var succeeded = false
    defer {
      close(descriptor)
      if !succeeded { unlink(temporary.path) }
    }
    let written = data.withUnsafeBytes { bytes in
      bytes.isEmpty ? 0 : write(descriptor, bytes.baseAddress, bytes.count)
    }
    guard written == data.count else { throw failure("cannot write", temporary) }
    guard fsync(descriptor) == 0 else { throw failure("cannot flush", temporary) }
    guard rename(temporary.path, url.path) == 0 else { throw failure("cannot replace", url) }
    succeeded = true
  }

  /// Copies a file, and makes the copy private even when the original is not.
  static func copy(from source: URL, to destination: URL) throws {
    try FileManager.default.copyItem(at: source, to: destination)
    try restrict(destination, to: fileMode)
  }

  /// Sets the permission bits of an existing file or directory.
  static func restrict(_ url: URL, to mode: mode_t) throws {
    guard chmod(url.path, mode) == 0 else { throw failure("cannot restrict", url) }
  }

  private static func failure(_ what: String, _ url: URL) -> CocoaError {
    CocoaError(
      .fileWriteUnknown,
      userInfo: [
        NSFilePathErrorKey: url.path,
        NSLocalizedDescriptionKey: "\(what) \(url.path): \(String(cString: strerror(errno)))",
      ])
  }
}
