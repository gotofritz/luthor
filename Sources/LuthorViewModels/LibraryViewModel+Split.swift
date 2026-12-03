import LuthorDomain

// Splitting a planned task in two on the day shown. In its own file (SwiftLint file_length) rather than
// suppressed.
extension LibraryViewModel {
  /// The split a task starts with, see `SplitEditor.proposal`; `nil` if the task is not on the calendar.
  public func splitEditor(of taskID: TaskID) -> SplitEditor? {
    guard let slot = planSlots.first(where: { $0.entry.task.id == taskID }) else { return nil }
    return SplitEditor.proposal(
      start: slot.start, end: slot.end, estimate: slot.end - slot.start, now: planDate == today ? minuteOfDay : nil,
      limit: dayLimit)
  }

  /// The times a split starts with; `nil` if the task is not on the calendar.
  public func splitDefaults(of taskID: TaskID) -> SplitTimes? {
    splitEditor(of: taskID)?.times
  }

  /// Splits a planned task. A gets the times of `times`; B becomes a session of the same task. With `deferring`
  /// B is not put on the day: it is a new task, a copy of this one of the length of B, that goes back among
  /// the candidates and does not repeat. Nothing happens unless A ends after it starts, and B too unless it is
  /// deferred.
  public func splitTask(_ taskID: TaskID, times: SplitTimes, deferring: Bool) {
    guard times.aEnd > times.aStart, deferring || times.bEnd > times.bStart else { return }
    groupingUndo {
      if deferring {
        let minutes = times.bEnd > times.bStart ? times.bEnd - times.bStart : 30
        let day = clock()
        let events = perform { (log) throws(CommandError) in
          try commands.duplicate(taskID: taskID, today: day, log: log)
        }
        for case .taskDuplicated(let duplicated) in events.map(\.payload) {
          // A copy cannot be taken back as an event of its own, so undoing the split deletes it.
          undoGroup?.append(
            UndoStep(
              forward: [.taskDuplicated(duplicated)], backward: [.taskDeleted(TaskDeleted(taskID: duplicated.copy))]))
          estimate(duplicated.copy, as: minutes)
          // The copy is the rest of this occurrence, not a new series.
          stopRepeating(duplicated.copy)
        }
      } else {
        addSession(of: taskID, start: times.bStart, end: times.bEnd)
      }
      setTimes(taskID, start: times.aStart, end: times.aEnd)
    }
  }
}
