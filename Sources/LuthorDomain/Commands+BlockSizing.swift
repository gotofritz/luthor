// How a task's blocks follow its estimate and its day. In its own file (SwiftLint file_length) rather than suppressed.
extension Commands {
  /// The length in minutes a block of `taskID` has by default: the task's estimate, or the context's default one.
  func estimatedLength(of taskID: TaskID, in state: LibraryState) -> Int {
    guard let task = state.openItem(taskID) else { return 0 }
    return task.estimate ?? state.settings(for: task.contextID).defaultEstimateMinutes
  }

  /// The events that give the open blocks of `taskID` the length of its estimate, as the log stands: each open block
  /// on `today` or later (all if `today` is `nil`) that was not sized by hand, the estimate being the ideal length
  /// of one block. A ticked block keeps its length, and a block stops at the end of the day.
  func resizeBlocks(ofTask taskID: TaskID, from today: CalendarDate?, log: [EventEnvelope]) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let length = estimatedLength(of: taskID, in: state)
    let open = state.blocks(of: taskID).filter { entry in
      !entry.block.isDone && !entry.block.isSizedByHand && (today.map { $0 <= entry.date } ?? true)
    }
    var events: [EventEnvelope] = []
    for (date, block) in open {
      let end = min(block.start + length, DayHours.latest)
      guard end != block.end, let place = state.block(block.id) else { continue }
      let set = BlockSet(
        blockID: block.id, contextID: place.contextID, date: date, start: block.start, end: end, taskID: taskID,
        title: nil, entryID: block.entryID, sizedByHand: nil)
      events.append(envelope(EventID(ids.next()), .blockSet(set), log: log + events))
    }
    return events
  }

  /// Plans the open task `taskID` for `date`, as picked on its card, and takes its open blocks on the day it was
  /// planned for with it, keeping their times and lengths. A ticked block stays where it was, as history. Planning
  /// it for the day it has writes nothing.
  public func moveToDay(taskID: TaskID, to date: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let first = libraryState(from: log)
    guard let task = first.openTasks.first(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    guard task.priority != .someday else { throw .someday(taskID) }
    var events: [EventEnvelope] = []
    if first.delegation(of: taskID) != nil {
      events = [envelope(EventID(ids.next()), .taskReclaimed(TaskReclaimed(taskID: taskID)), log: log)]
    }
    let state = libraryState(from: log + events)
    guard !state.isOn(taskID, day: date) else { return events }
    let from = state.scheduledDate(of: taskID)
    for block in from.map({ state.blocks(of: taskID, on: $0) }) ?? [] where !block.isDone {
      guard let place = state.block(block.id) else { continue }
      let moved = BlockSet(
        blockID: block.id, contextID: place.contextID, date: date, start: block.start, end: block.end,
        taskID: taskID, title: nil, entryID: block.entryID, sizedByHand: block.isSizedByHand ? true : nil)
      events.append(envelope(EventID(ids.next()), .blockSet(moved), log: log + events))
      if let entryID = block.entryID,
        let held = state.entries(of: taskID).first(where: { $0.id == entryID }), held.isDone != true
      {
        events.append(movedEntry(held, of: taskID, to: date, start: block.start, log: log + events))
      }
    }
    return events + putOnDay(of: taskID, to: date, from: from, log: log + events)
  }
}
