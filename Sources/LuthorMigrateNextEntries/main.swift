import Foundation
import LuthorStore

// One-off tool, deleted once run (see NextEntryMigration).
let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "")
exit(
  NextEntryMigration.main(
    arguments: Array(CommandLine.arguments.dropFirst()), home: FileManager.default.homeDirectoryForCurrentUser,
    stamp: stamp
  ) { print($0) })
