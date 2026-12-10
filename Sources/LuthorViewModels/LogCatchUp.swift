import LuthorDomain
import LuthorStore

/// What a view model holds of the log: the state, the events it was replayed from and how far the log was read,
/// the damaged lines found, and the highest Lamport counter. A value, so the log can be read into a copy away from
/// the main actor and the copy swapped in whole.
struct LogSnapshot: Sendable {
  var state = LibraryState.replay([])
  var held = HeldLog()
  var problems: [LogProblem] = []
  var lamport: UInt64 = 0
}

/// The events a view model's state was replayed from, with the cursor to read on from.
struct HeldLog: Sendable {
  var events: [EventEnvelope] = []
  var ids: Set<EventID> = []
  /// The event that sorts last in replay order: events after it can be applied on top of the state.
  var last: EventEnvelope?
  var cursor: LogCursor?
  /// Whether `events` lack the ones the state was restored from a snapshot with. Such a log cannot replay the
  /// state itself, so an event that sorts before `last` sends the reader back to the whole log.
  var isPartial = false

  /// Keeps `events`, once each, in place of those held before.
  init(_ events: [EventEnvelope] = [], cursor: LogCursor? = nil) {
    self.cursor = cursor
    for event in events where ids.insert(event.id).inserted { self.events.append(event) }
    last = self.events.max(by: EventEnvelope.replayOrder)
  }

  /// The state of a snapshot: nothing held, `last` the event that sorted last in it, and `cursor` where it was read to.
  init(restoredAfter last: EventEnvelope?, cursor: LogCursor) {
    self.last = last
    self.cursor = cursor
    isPartial = true
  }

  /// Lets go of the events held, which a snapshot now stands for; `last` and `cursor` stay.
  mutating func release() {
    events = []
    ids = []
    isPartial = true
  }

  /// Adds events not held yet, and returns them.
  mutating func add(_ new: [EventEnvelope]) -> [EventEnvelope] {
    let fresh = new.filter { ids.insert($0.id).inserted }
    events += fresh
    last = (fresh + [last].compactMap { $0 }).max(by: EventEnvelope.replayOrder)
    return fresh
  }
}

/// Brings a snapshot up to the log. No state of its own and no actor, so it runs wherever it is called.
enum LogCatchUp {
  struct Result: Sendable {
    var snapshot: LogSnapshot
    /// The log's change token from before the read, so a write during it is noticed next time.
    var token: String?
    /// Whether the state differs from the one given.
    var changed: Bool
    /// Why the state could not be saved for the next start, if it was due and failed.
    var saveFailure: String?
  }

  /// Reads only what was appended since the last read if the log can tell, else all of it. With `saving`, the state
  /// is saved once as many events as its interval have been held since the last save, and they are let go of.
  static func run(
    _ snapshot: LogSnapshot, log: any EventLog, saving file: StateSnapshotFile? = nil
  ) throws(EventLogError) -> Result {
    var next = snapshot
    let token = log.changeToken()
    if let cursor = snapshot.held.cursor, let reading = try log.readIncrement(since: cursor) {
      let first = reading.events.filter { !snapshot.held.ids.contains($0.id) }.min(by: EventEnvelope.replayOrder)
      let isAfterAll = first.map { first in snapshot.held.last.map { EventEnvelope.replayOrder($0, first) } ?? true }
      // Events that sort before what a snapshot stands for cannot be put in place without all the events.
      if !(isAfterAll == false && snapshot.held.isPartial) {
        next.held.cursor = reading.cursor
        for problem in reading.problems where !next.problems.contains(problem) { next.problems.append(problem) }
        let fresh = next.held.add(reading.events)
        guard !fresh.isEmpty else {
          return finish(next, token: token, changed: false, saving: file)
        }
        if isAfterAll == true {
          next.state.append(fresh)
        } else {
          // Another device wrote what sorts before something already applied: only a replay puts it in place.
          next.state = LibraryState.replay(next.held.events)
        }
        next.lamport = fresh.reduce(next.lamport) { max($0, $1.lamport) }
        return finish(next, token: token, changed: true, saving: file)
      }
    }
    let reading = try log.readReportingProblems()
    next.problems = reading.problems
    next.state = LibraryState.replay(reading.events)
    next.held = HeldLog(reading.events, cursor: reading.cursor)
    next.lamport = reading.events.reduce(0) { max($0, $1.lamport) }
    return finish(next, token: token, changed: next.state != snapshot.state, saving: file)
  }

  /// Saves the state if it is due. The cursor of the snapshot is the one just read to, which covers every event held:
  /// the ones this Mac wrote itself are read again, and held once.
  private static func finish(
    _ snapshot: LogSnapshot, token: String?, changed: Bool, saving file: StateSnapshotFile?
  ) -> Result {
    var next = snapshot
    var failure: String?
    if let file, next.held.events.count >= file.interval, let cursor = next.held.cursor {
      do {
        try file.save(
          StateSnapshot(
            state: next.state, cursor: cursor, last: next.held.last, lamport: next.lamport, problems: next.problems))
        next.held.release()
      } catch {
        failure = "cannot save the state for the next start: \(error)"
      }
    }
    return Result(snapshot: next, token: token, changed: changed, saveFailure: failure)
  }
}
