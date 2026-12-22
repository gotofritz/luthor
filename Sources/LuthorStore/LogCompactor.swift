import Foundation
import LuthorDomain

#if canImport(Glibc)
  import Glibc
#elseif canImport(Darwin)
  import Darwin
#endif

/// What a compaction did.
public struct LogCompaction: Equatable, Sendable {
  public let eventsBefore: Int
  public let eventsAfter: Int
  /// Where the old log files and a YAML copy of the library were put.
  public let backupFolder: URL

  public init(eventsBefore: Int, eventsAfter: Int, backupFolder: URL) {
    self.eventsBefore = eventsBefore
    self.eventsAfter = eventsAfter
    self.backupFolder = backupFolder
  }
}

/// Rebuilds the log from the library it holds: backs up the log files and a YAML copy, writes a log that
/// has one short run of events for each item, and replaces the old files with it. What a compaction may
/// forget is only the history of how the library came to be; the library itself, the plan of the days and
/// the daily review (time logged, reviewed days) are carried over. It refuses, and changes nothing, when
/// the log holds events this build cannot read, or when a log file changed while it was working.
/// Nothing is deleted before the backup is complete and the new log has been checked to hold the same state.
public enum LogCompactor {
  /// `stamp` names the backup folder, `compact-<stamp>`, under `backups` next to the log. `beforeSwap` runs
  /// once the new log is checked and backed up, just before the old files are replaced.
  /// `diagnostics` is told how it ended, and why when it failed. The events it writes for the library carry the
  /// time of `clock`; the plan and review events it carries over keep the time they had.
  @discardableResult
  public static func compact(
    configuration: LuthorConfiguration, ids: any IDGenerator, clock: (any WallClock)? = nil, stamp: String,
    retiring: [String] = [], at time: String = "", compaction: String = "",
    beforeSwap: () throws -> Void = {}, diagnostics: DiagnosticsLog? = nil
  ) throws(EventLogError) -> LogCompaction {
    let began = ContinuousClock.now
    do {
      let job = Job(
        configuration: configuration, ids: ids, clock: clock, stamp: stamp,
        retirement: Retirement(devices: retiring, time: time, compaction: compaction), diagnostics: diagnostics)
      let result = try rebuild(job, beforeSwap: beforeSwap)
      diagnostics?.record(
        "compacted \(result.eventsBefore) to \(result.eventsAfter) events, backup in \(result.backupFolder.path)")
      diagnostics?.debug { "compaction took \(Self.milliseconds(since: began)) ms" }
      return result
    } catch {
      diagnostics?.record("compaction failed: \(error)")
      diagnostics?.debug { "compaction stopped after \(Self.milliseconds(since: began)) ms" }
      throw error
    }
  }

  /// The devices a compaction disconnects: their files are folded in like any other device's, and a record of each
  /// is written once the swap is done.
  private struct Retirement {
    let devices: [String]
    let time: String
    let compaction: String

    /// Refuses, before anything is changed, a Mac retiring itself or a log with no shared folder to retire from.
    func validate(for configuration: LuthorConfiguration) throws(EventLogError) {
      if devices.contains(CompactionHandshake.token(for: configuration.deviceID)) {
        throw .ioFailure("This Mac cannot disconnect itself; nothing was changed.")
      }
      if !devices.isEmpty && configuration.syncDirectory == nil {
        throw .ioFailure("Only a shared folder has devices to disconnect; nothing was changed.")
      }
    }

    func record(in folder: URL, by configuration: LuthorConfiguration) throws(EventLogError) {
      let retired = RetiredDevices(directory: folder)
      for device in devices {
        try retired.retire(
          RetiredDevice(
            device: device, retiredBy: CompactionHandshake.token(for: configuration.deviceID), retiredAt: time,
            compaction: compaction))
      }
    }
  }

  /// What one compaction is given.
  private struct Job {
    let configuration: LuthorConfiguration
    let ids: any IDGenerator
    let clock: (any WallClock)?
    let stamp: String
    let retirement: Retirement
    let diagnostics: DiagnosticsLog?
  }

  private static func milliseconds(since start: ContinuousClock.Instant) -> Int {
    let elapsed = ContinuousClock.now - start
    return Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000)
  }

  private static func rebuild(_ job: Job, beforeSwap: () throws -> Void) throws(EventLogError) -> LogCompaction {
    let (configuration, ids, clock, stamp) = (job.configuration, job.ids, job.clock, job.stamp)
    try job.retirement.validate(for: configuration)
    let folder = configuration.syncDirectory ?? configuration.logURL.deletingLastPathComponent()
    let ownName =
      configuration.syncDirectory == nil
      ? configuration.logURL.lastPathComponent : DeviceFilesEventLog.fileName(for: configuration.deviceID)
    let oldFiles = try configuration.logFiles()
    let sizesBefore = try sizes(of: oldFiles)
    let before = try configuration.makeEventLog().readAll()
    let diagnostics = job.diagnostics
    diagnostics?.debug {
      "compaction started: \(before.count) events in \(oldFiles.count) files "
        + "(\(oldFiles.map(\.lastPathComponent).joined(separator: ", "))), device \(configuration.deviceID.rawValue)"
    }
    try refuseEventsOfANewerBuild(in: oldFiles)
    diagnostics?.debug { "compaction check passed: no event this build cannot read" }
    let export = LibraryState.replay(before).export()
    let yaml = try LibraryText.export(export)
    let after: [EventEnvelope]
    do {
      after = try Commands(deviceID: configuration.deviceID, ids: ids, clock: clock).importLibrary(
        export, log: [], startingAfter: before.map(\.lamport).max() ?? 0)
    } catch {
      throw .ioFailure("cannot rebuild the log: \(error)")
    }
    let rebuilt =
      after
      + carriedOver(
        from: before, after: after, library: export,
        configuration: configuration, ids: ids)
    try verify(rebuilt, carriedOverFrom: after, for: export, replacing: before, diagnostics: diagnostics)

    let backup = folder.appendingPathComponent("backups").appendingPathComponent("compact-\(stamp)")
    try back(up: oldFiles, yaml: yaml, into: backup)
    diagnostics?.debug { "compaction backup made: \(backup.path)" }
    do {
      try beforeSwap()
    } catch {
      throw .ioFailure("compaction stopped, nothing was changed: \(error)")
    }
    try requireUnchanged(oldFiles, sizes: sizesBefore)
    try replace(oldFiles, ownName: ownName, in: folder, with: rebuilt, stamp: stamp)
    diagnostics?.debug { "compaction swapped in \(rebuilt.count) events" }
    try job.retirement.record(in: folder, by: configuration)
    // The saved state belongs to the files just replaced: its cursor points into them.
    try configuration.makeSnapshotFile().remove()
    return LogCompaction(eventsBefore: before.count, eventsAfter: rebuilt.count, backupFolder: backup)
  }

  /// Checks that the rebuilt log holds the same library, and the same plan and review, as the log it replaces.
  private static func verify(
    _ rebuilt: [EventEnvelope], carriedOverFrom after: [EventEnvelope], for export: LibraryExport,
    replacing before: [EventEnvelope], diagnostics: DiagnosticsLog?
  ) throws(EventLogError) {
    let expected = LibraryState.replay(before)
    let actual = LibraryState.replay(rebuilt)
    diagnostics?.debug {
      "compaction rebuilt \(rebuilt.count) events (\(after.count) for \(export.items.count) items, "
        + "\(rebuilt.count - after.count) carried over)"
    }
    if let difference = export.firstDifference(from: actual.export()) {
      throw .ioFailure("the rebuilt log does not hold the same library (\(difference)); nothing was changed")
    }
    diagnostics?.debug { "compaction check passed: library, \(export.items.count) items" }
    if let difference = expected.firstDifferenceInPlanAndReview(from: actual) {
      throw .ioFailure("the rebuilt log does not hold the same plan and review (\(difference)); nothing was changed")
    }
    diagnostics?.debug { "compaction check passed: plan and review" }
  }

  /// The events an export cannot hold (the plan of the days, the daily review), as they were, in replay order,
  /// with new IDs and Lamport counters that follow the rebuilt events. Those about a context or a task that was
  /// deleted are left out, as the rebuilt log has neither.
  private static func carriedOver(
    from before: [EventEnvelope], after: [EventEnvelope], library: LibraryExport,
    configuration: LuthorConfiguration, ids: any IDGenerator
  ) -> [EventEnvelope] {
    let contexts = Set(library.contexts.map(\.id))
    let tasks = Set(library.items.map(\.id))
    var next = (after.map(\.lamport).max() ?? before.map(\.lamport).max() ?? 0) + 1
    var seen = Set<EventID>()
    var carried: [EventEnvelope] = []
    func carry(_ payload: EventPayload, writtenAt: Timestamp?) {
      carried.append(
        EventEnvelope(
          id: EventID(ids.next()), deviceID: configuration.deviceID, lamport: next, payload: payload,
          writtenAt: writtenAt))
      next += 1
    }
    for event in LibraryState.appliedEvents(in: before)
    where event.payload.isBeyondExport && event.payload.plannedContext.map(contexts.contains) ?? true
      && event.payload.plannedTasks.allSatisfy(tasks.contains) && seen.insert(event.id).inserted
    {
      // Starts are carried as they stand, below: planning a task again undoes one, and only the events that
      // changed the plan would say so.
      switch event.payload {
      case .taskStartSet, .calendarEventMatched, .calendarEventUnmatched, .blockSet, .blockRemoved, .blockTicked:
        continue
      default: carry(event.payload, writtenAt: event.writtenAt)
      }
    }
    let standing = LibraryState.replay(before)
    // The blocks: what stands, not how it came to. Before the starts, which are ignored for a task not on the day.
    for payload in standing.standingBlockEvents where payload.plannedTasks.allSatisfy(tasks.contains) {
      carry(payload, writtenAt: nil)
    }
    for start in standing.legacyStarts where tasks.contains(start.taskID) {
      carry(.taskStartSet(start), writtenAt: nil)
    }
    // The same for the matches: matching an event again changes it, and a task deleted takes its match.
    for match in standing.standingMatches where tasks.contains(match.taskID) {
      carry(.calendarEventMatched(match), writtenAt: nil)
    }
    return carried
  }

  /// Compacting writes the library back from what this build understands, so a line it skipped would be lost. The
  /// lines of retired event types are no loss: replay never used them, and the backup keeps them.
  private static func refuseEventsOfANewerBuild(in files: [URL]) throws(EventLogError) {
    for file in files {
      let text: String
      do {
        text = try String(contentsOf: file, encoding: .utf8)
      } catch {
        throw .ioFailure("cannot read \(file.path): \(error)")
      }
      let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
      for (index, line) in lines.enumerated() where !line.allSatisfy(\.isWhitespace) {
        let known: EventEnvelope?
        do {
          known = try EventLine.decodeIfKnown(String(line))
        } catch {
          continue  // A damaged line, or a tail still syncing; reading the log has reported it.
        }
        if known == nil && !EventLine.isRetired(String(line)) {
          let type = EventLine.typeName(ofLine: String(line)) ?? "unknown"
          throw .ioFailure(
            "\(file.lastPathComponent) line \(index + 1) is a \(type) event this build cannot read, "
              + "probably written by a newer version of Luthor, which compacting would delete. "
              + "Update Luthor first; nothing was changed.")
        }
      }
    }
  }

  private static func sizes(of files: [URL]) throws(EventLogError) -> [URL: UInt64] {
    var sizes: [URL: UInt64] = [:]
    for file in files {
      do {
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        sizes[file] = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
      } catch {
        throw .ioFailure("cannot look at \(file.path): \(error)")
      }
    }
    return sizes
  }

  /// A file that grew since the log was read holds events the new log lacks; replacing it would lose them.
  private static func requireUnchanged(_ files: [URL], sizes expected: [URL: UInt64]) throws(EventLogError) {
    let now = try sizes(of: files)
    if let changed = files.first(where: { now[$0] != expected[$0] }) {
      throw .ioFailure("\(changed.lastPathComponent) changed while compacting; nothing was changed. Try again.")
    }
  }

  private static func back(up files: [URL], yaml: String, into backup: URL) throws(EventLogError) {
    do {
      try PrivateFiles.createDirectory(at: backup)
      for file in files {
        try PrivateFiles.copy(from: file, to: backup.appendingPathComponent(file.lastPathComponent))
      }
      try PrivateFiles.writeFile(Data(yaml.utf8), to: backup.appendingPathComponent("library.yml"))
    } catch {
      throw .ioFailure("cannot back up the log, nothing was changed: \(error)")
    }
  }

  /// Writes the new log beside the old one and swaps it in for this device's file, then removes the other
  /// devices' files aside as `<name>.compacted-<stamp>`, which no reader takes for a device's log. They are not
  /// deleted: a device that missed the handshake may have written to its file after the checks.
  private static func replace(
    _ oldFiles: [URL], ownName: String, in folder: URL, with events: [EventEnvelope], stamp: String
  ) throws(EventLogError) {
    let own = folder.appendingPathComponent(ownName)
    let temporary = folder.appendingPathComponent(ownName + ".new")
    do {
      if FileManager.default.fileExists(atPath: temporary.path) {
        try FileManager.default.removeItem(at: temporary)
      }
      try PrivateFiles.writeFile(Data(), to: temporary)
    } catch {
      throw .ioFailure("cannot write the new log, nothing was changed: \(error)")
    }
    try JSONLinesEventLog(fileURL: temporary).append(events)
    do {
      if FileManager.default.fileExists(atPath: own.path) {
        // rename(2) replaces atomically on every platform; Foundation's replaceItemAt fails on Linux.
        guard rename(temporary.path, own.path) == 0 else {
          throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: String(cString: strerror(errno))])
        }
      } else {
        try FileManager.default.moveItem(at: temporary, to: own)
      }
      for file in oldFiles where file.lastPathComponent != ownName {
        let aside = file.deletingLastPathComponent().appendingPathComponent(
          file.lastPathComponent + ".compacted-" + stamp)
        if FileManager.default.fileExists(atPath: aside.path) { try FileManager.default.removeItem(at: aside) }
        try FileManager.default.moveItem(at: file, to: aside)
        try PrivateFiles.restrict(aside, to: PrivateFiles.fileMode)
      }
    } catch {
      throw .ioFailure("cannot replace the log; the backup is in \(folder.path)/backups: \(error)")
    }
  }
}
