import LuthorStore

// What goes to the diagnostics log: failures to read the log, told once each, never the text of a task.
extension LibraryViewModel {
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
