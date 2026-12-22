import Foundation
import LuthorDomain
import LuthorStore

// One-off: gives every open task planned for a day an entry that carries it. Run through
// `scripts/migrate-plan-entries.sh`, which explains the arguments. Delete with it once every Mac has run it.

let usage = "usage: migrate-plan-entries [--check] --device DEVICE_ID FILE_OR_FOLDER"

var arguments = Array(CommandLine.arguments.dropFirst())
var apply = true
var device: String?
var path: String?
while let argument = arguments.first {
  arguments.removeFirst()
  switch argument {
  case "--check": apply = false
  case "--device": device = arguments.isEmpty ? nil : arguments.removeFirst()
  default: path = argument
  }
}
guard let device, let path else {
  FileHandle.standardError.write(Data((usage + "\n").utf8))
  exit(2)
}
do {
  let outcome = try PlanEntryMigration.run(
    at: URL(fileURLWithPath: path), deviceID: DeviceID(device), apply: apply)
  if outcome.tasks.isEmpty {
    print("up to date: \(path)")
  } else {
    print("\(apply ? "added entries to" : "would add entries to") \(outcome.tasks.count) task(s):")
    outcome.tasks.forEach { print("  \($0)") }
    outcome.backups.forEach { print("backup: \($0.path)") }
  }
  exit(apply || outcome.tasks.isEmpty ? 0 : 1)
} catch {
  FileHandle.standardError.write(Data("migrate-plan-entries: \(error)\n".utf8))
  exit(2)
}
