// Splitting a task into steps: one task, its steps and a block for each, no clone. In its own file (SwiftLint
// file_length) rather than suppressed.
extension Commands {
  /// What the two steps a split makes of a task with no steps are called.
  static func splitStepText(_ number: Int) -> String { "Step \(number)" }

  /// Splits the open task `taskID` into steps on `date`: it is put in steps mode and a block for each of the two
  /// parts is on the day. Part A is the block `blockID` (the task's first block that is not ticked on the day if
  /// none is given, or a new one) with the times `first`, for the step it points at, or else the first step that is not
  /// ticked and has no block, or a new one. Part B is a new step right after it with a block of the times `second`, or,
  /// when `second` is `nil`, a step with no block. A task with no steps gets "Step 1" and "Step 2", any other new step is
  /// a dash. A series is not split (nothing is written).
  public func splitIntoSteps(
    taskID: TaskID, on date: CalendarDate, first: DayHours, second: DayHours?, keeping blockID: BlockID? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    guard first.isValid, second?.isValid ?? true else { throw .invalidHours }
    guard state.repeatRule(of: taskID) == nil else { return [] }
    var events: [EventEnvelope] = []
    func add(_ payload: EventPayload) {
      events.append(envelope(EventID(ids.next()), payload, log: log + events))
    }
    if state.scheduledDate(of: taskID) == nil {
      events += try schedule(taskID: taskID, on: date, log: log)
    }
    // The entry that planning made for the day is one of the task's entries now.
    let current = libraryState(from: log + events)
    let live = current.openItem(taskID) ?? task
    let held = blockID.flatMap { current.block($0)?.block } ?? current.blocks(of: taskID, on: date).first { !$0.isDone }
    let named = live.entries.allSatisfy { $0.isDone == false && $0.text == Self.newStepText }
    var entries = live.entries
    let attached = Set(current.blocks(of: taskID).compactMap(\.block.entryID))
    let free = { (entry: TaskEntry) in entry.isDone == false && !attached.contains(entry.id) }
    let stepA =
      entries.first { $0.id == held?.entryID && $0.isDone == false } ?? entries.first(where: free)
      ?? TaskEntry(
        id: EntryID(ids.next()), text: named ? Self.splitStepText(1) : Self.newStepText, isDone: false)
    if !entries.contains(where: { $0.id == stepA.id }) {
      add(.entrySet(EntrySet(entryID: stepA.id, taskID: taskID, text: stepA.text, isDone: false)))
      entries.append(stepA)
    } else if named, stepA.text == Self.newStepText {
      add(
        .entrySet(
          EntrySet(
            entryID: stepA.id, taskID: taskID, text: Self.splitStepText(1), isDone: false, date: stepA.date,
            start: stepA.start, minutes: stepA.minutes)))
    }
    let stepB = EntryID(ids.next())
    let position = entries.firstIndex { $0.id == stepA.id }.map { $0 + 1 }
    add(
      .entrySet(
        EntrySet(
          entryID: stepB, taskID: taskID, text: named ? Self.splitStepText(2) : Self.newStepText, isDone: false,
          position: position)))
    let contextID = task.contextID
    func block(_ id: BlockID, _ hours: DayHours, _ entry: EntryID) {
      add(
        .blockSet(
          BlockSet(
            blockID: id, contextID: contextID, date: date, start: hours.start, end: hours.end, taskID: taskID,
            title: nil, entryID: entry, sizedByHand: nil)))
    }
    block(held?.id ?? BlockID(ids.next()), first, stepA.id)
    if let second { block(BlockID(ids.next()), second, stepB) }
    return events
  }
}
