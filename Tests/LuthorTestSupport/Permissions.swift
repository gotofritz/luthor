import Foundation

/// The permission bits of a file or directory (`0o600`, `0o700`), read with `stat`.
public func permissions(of url: URL) throws -> Int {
  var info = stat()
  guard stat(url.path, &info) == 0 else {
    throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
  }
  return Int(info.st_mode) & 0o777
}

/// Sets the permission bits, to make a file as an older build or another tool left it.
public func setPermissions(_ mode: Int, of url: URL) throws {
  try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
}
