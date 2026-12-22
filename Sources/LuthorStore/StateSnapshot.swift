import Foundation
import LuthorDomain

/// The state a replay made, kept with how far the log was read, so a start need not replay it all again.
public struct StateSnapshot: Equatable, Sendable {
  public var state: LibraryState
  public var cursor: LogCursor
  /// The event that sorts last in replay order among those the state holds.
  public var last: EventEnvelope?
  public var lamport: UInt64
  public var problems: [LogProblem]

  public init(
    state: LibraryState, cursor: LogCursor, last: EventEnvelope?, lamport: UInt64, problems: [LogProblem]
  ) {
    self.state = state
    self.cursor = cursor
    self.last = last
    self.lamport = lamport
    self.problems = problems
  }
}

/// The file a snapshot is kept in, on this Mac only.
public struct StateSnapshotFile: Sendable {
  public let url: URL
  public let location: String
  public let interval: Int

  public static let defaultInterval = 1000

  /// What a replay makes of the same events, numbered. A snapshot of another revision is not trusted. Raise it
  /// whenever the reducers or the state change in what they make of an event: `StateSnapshotTests` fails then,
  /// through the golden log.
  public static let revision = 10

  public init(url: URL, location: String, interval: Int = StateSnapshotFile.defaultInterval) {
    self.url = url
    self.location = location
    self.interval = interval
  }

  /// Writes the snapshot, replacing the one there, in one rename so a reader never sees half of it.
  public func save(_ snapshot: StateSnapshot) throws(EventLogError) {
    var last: String?
    if let event = snapshot.last { last = try EventLine.encode(event) }
    let document = Document(
      revision: Self.revision, location: location, state: snapshot.state, cursor: snapshot.cursor, last: last,
      lamport: snapshot.lamport, problems: snapshot.problems)
    do {
      try PrivateFiles.createDirectory(at: url.deletingLastPathComponent())
      try PrivateFiles.writeFile(try JSONEncoder().encode(document), to: url)
    } catch {
      throw .ioFailure("cannot write \(url.path): \(error)")
    }
  }

  /// The snapshot kept, or `nil` if there is none a start can trust: no file, a file that is not a snapshot, one
  /// of another revision or of another log. A snapshot is a cache, so none of these is an error: the log is read
  /// whole instead.
  public func load() throws(EventLogError) -> StateSnapshot? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let data: Data
    do {
      data = try Data(contentsOf: url)
    } catch {
      throw .ioFailure("cannot read \(url.path): \(error)")
    }
    guard let document = try? JSONDecoder().decode(Document.self, from: data),
      document.revision == Self.revision, document.location == location
    else { return nil }
    var last: EventEnvelope?
    if let line = document.last {
      guard let event = try? EventLine.decode(line) else { return nil }
      last = event
    }
    return StateSnapshot(
      state: document.state, cursor: document.cursor, last: last, lamport: document.lamport,
      problems: document.problems)
  }

  /// Deletes the snapshot; none is fine.
  public func remove() throws(EventLogError) {
    guard FileManager.default.fileExists(atPath: url.path) else { return }
    do {
      try FileManager.default.removeItem(at: url)
    } catch {
      throw .ioFailure("cannot remove \(url.path): \(error)")
    }
  }

  private struct Document: Codable {
    var revision: Int
    var location: String
    var state: LibraryState
    var cursor: LogCursor
    var last: String?
    var lamport: UInt64
    var problems: [LogProblem]
  }
}
