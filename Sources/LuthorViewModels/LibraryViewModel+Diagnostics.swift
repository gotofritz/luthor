import LuthorDomain
import LuthorStore

// What goes to the diagnostics log: failures to read the log, told once each, and while Developer mode is on, what
// the app did and how long it took. Never the text of a task: only types, IDs, counts and timings.
extension LibraryViewModel {
  /// Tells `onDiagnostic` the message as a `debug:` line, only while Developer mode is on.
  func debug(_ message: () -> String) {
    guard isDeveloperMode() else { return }
    onDiagnostic?("debug: " + message())
  }

  /// The events a command wrote, by type, event ID, Lamport counter and the item they are about, each as the first
  /// eight characters of its ID.
  func describe(written events: [EventEnvelope]) -> String {
    let parts = events.map { event in
      let items = Self.itemIDs(in: event.payload).map(\.short)
      let about = items.isEmpty ? "" : ", task " + items.joined(separator: " ")
      return
        "\(EventLine.typeName(of: event.payload)) (event \(event.id.rawValue.prefix(8)), lamport \(event.lamport)\(about))"
    }
    return "wrote " + parts.joined(separator: "; ")
  }

  /// The IDs of the items an event names in a field of its own (`taskID`, `id`), found without reading any text.
  private static func itemIDs(in payload: EventPayload) -> [TaskID] {
    Mirror(reflecting: payload.data).children.compactMap { $0.value as? TaskID }
  }

  /// How long since `start`, as text for a debug line.
  static func took(since start: ContinuousClock.Instant) -> String {
    let elapsed = ContinuousClock.now - start
    return "\(Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000)) ms"
  }

  /// Shows the failure, and tells `onDiagnostic` unless the same one is already shown (the log is read often).
  func showReadFailure(_ error: EventLogError) {
    let message = Self.describe(error)
    if errorMessage != message { onDiagnostic?("cannot read the log: \(message)") }
    errorMessage = message
  }

  /// Tells `onDiagnostic` of unreadable lines that were not there at the last read, with where they are.
  func reportProblems(since before: [LogProblem]) {
    let new = logProblems.filter { !before.contains($0) }
    guard !new.isEmpty else { return }
    let places = new.prefix(5).map { "line \($0.line) of \($0.file)" }.joined(separator: ", ")
    let more = new.count > 5 ? ", and more" : ""
    onDiagnostic?("\(new.count) unreadable \(new.count == 1 ? "line" : "lines") in the event log: \(places)\(more)")
  }
}
