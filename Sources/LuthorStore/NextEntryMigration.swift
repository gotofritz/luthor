import Foundation
import LuthorDomain

/// One-off migration for the next occurrence of a repeating task becoming an entry (see the change
/// `merge-steps-into-multiple`). Appends, for each open repeating task that has a due date and no entry for its next
/// occurrence, the entry that setting the repeat now makes, written by the real command. Backs the log up first and
/// writes nothing when run again. Delete this file, its test, its executable and its lines in AGENTS.md once the
/// user has run it.
public enum NextEntryMigration {
  public struct Result: Equatable, Sendable {
    public var tasks: [TaskID]
    public var backup: URL?
    /// The titles of `tasks`, for what the tool says.
    public var titles: [String] = []
  }

  public enum Failure: Error, Equatable {
    case log(EventLogError)
    case command(CommandError)
    /// The backup is not the log: nothing was written.
    case backupDiffers(String)
  }

  public static func run(configuration: LuthorConfiguration, stamp: String) throws(Failure) -> Result {
    let log = configuration.makeEventLog()
    let events = try read(log)
    let commands = Commands.onThisMac(deviceID: configuration.deviceID)
    let state = LibraryState.replay(events)
    var added: [EventEnvelope] = []
    var tasks: [TaskID] = []
    var titles: [String] = []
    for task in state.contexts.flatMap({ state.context($0.id).openTasks }) where task.kind == nil {
      guard let rule = state.repeatRule(of: task.id), state.dueDate(of: task.id) != nil,
        state.nextEntry(of: task.id) == nil
      else { continue }
      do throws(CommandError) {
        added += try commands.setRepeat(taskID: task.id, to: rule, dueIfNone: nil, log: events + added)
      } catch {
        throw .command(error)
      }
      tasks.append(task.id)
      titles.append(task.title)
    }
    guard !added.isEmpty else { return Result(tasks: [], backup: nil) }
    let backup = try backUp(configuration, stamp: stamp)
    do {
      try log.append(added)
    } catch {
      throw .log(error)
    }
    return Result(tasks: tasks, backup: backup, titles: titles)
  }

  private static func read(_ log: any EventLog) throws(Failure) -> [EventEnvelope] {
    do {
      return try log.readAll()
    } catch {
      throw .log(error)
    }
  }

  /// Copies every log file into `backups/pre-next-entries-<stamp>@<device>`, and checks each copy against its file.
  private static func backUp(_ configuration: LuthorConfiguration, stamp: String) throws(Failure) -> URL {
    let folder = configuration.backupsFolder.appendingPathComponent(
      "pre-next-entries-\(stamp)@\(configuration.deviceToken)")
    do {
      try PrivateFiles.createDirectory(at: folder)
      for file in try configuration.logFiles() {
        let copy = folder.appendingPathComponent(file.lastPathComponent)
        try PrivateFiles.copy(from: file, to: copy)
        guard try Data(contentsOf: copy) == Data(contentsOf: file) else {
          throw Failure.backupDiffers(file.path)
        }
      }
    } catch let failure as Failure {
      throw failure
    } catch {
      throw .log(.ioFailure("cannot back up the log to \(folder.path): \(error)"))
    }
    return folder
  }

  /// The command line: `--log FILE` for the Home Folder log, or `--folder DIR --device NAME` for the shared
  /// folder (the name Settings → This Mac gives this Mac). Returns the exit status.
  public static func main(
    arguments: [String], home: URL, stamp: String, output: (String) -> Void
  ) -> Int32 {
    let configuration: LuthorConfiguration
    switch arguments.count {
    case 2 where arguments[0] == "--log":
      configuration = LuthorConfiguration(environment: ["LUTHOR_LOG": arguments[1]], home: home)
    case 4 where arguments[0] == "--folder" && arguments[2] == "--device":
      configuration = LuthorConfiguration(
        environment: ["LUTHOR_SYNC_DIR": arguments[1], "LUTHOR_DEVICE_ID": arguments[3]], home: home)
    default:
      output("usage: migrate-next-entries --log FILE | --folder DIR --device NAME")
      return 2
    }
    do {
      let result = try run(configuration: configuration, stamp: stamp)
      if result.tasks.isEmpty { output("nothing to add") }
      for title in result.titles { output("added the next entry of \(title)") }
      if let backup = result.backup { output("backup: \(backup.path)") }
      return 0
    } catch {
      output("migrate-next-entries failed, nothing more was written: \(error)")
      return 1
    }
  }
}
