// Planning commands: scheduling, ordering, delegating and deciding. In their own file
// (SwiftLint file_length) rather than suppressed.
extension Commands {
  /// Plans the open task `taskID` for `date`, moving it if it was planned for another day. Planning it for
  /// the day it has writes nothing. A delegated task is reclaimed first: planning it takes it back.
  /// The task leaves the day it was planned for, and its blocks on that day with it.
  public func schedule(taskID: TaskID, on date: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    try plan(taskID: taskID, on: date, leavingBlocks: false, log: log)
  }

  func plan(
    taskID: TaskID, on date: CalendarDate, leavingBlocks keep: Bool, syncingEntry: Bool = true, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openTasks.first(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    guard task.priority != .someday else { throw .someday(taskID) }
    guard state.scheduledDate(of: taskID) != date else { return [] }
    var events: [EventEnvelope] = []
    if !keep, let left = state.scheduledDate(of: taskID) {
      events += removeBlocks(ofTask: taskID, on: left, log: log)
    }
    if state.delegation(of: taskID) != nil {
      events = [envelope(EventID(ids.next()), .taskReclaimed(TaskReclaimed(taskID: taskID)), log: log)]
    }
    events.append(
      envelope(EventID(ids.next()), .taskScheduled(TaskScheduled(taskID: taskID, date: date)), log: log + events))
    if syncingEntry {
      events += syncPlanEntry(of: taskID, from: state.scheduledDate(of: taskID), log: log + events)
    }
    return events
  }

  /// Takes the open task `taskID` off its day. A task planned for no day writes nothing. A repeating task also loses
  /// its recurring date: its next entry keeps no date and its due date goes, and the rule stays.
  public func unschedule(taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    var events = try takeOffDay(taskID: taskID, log: log)
    if !events.isEmpty { events += clearRecurringDate(of: taskID, log: log + events) }
    return events
  }

  private func takeOffDay(taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.openTasks.contains(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    guard let day = state.scheduledDate(of: taskID) else { return [] }
    var events = removeBlocks(ofTask: taskID, on: day, log: log)
    events.append(envelope(EventID(ids.next()), .taskUnscheduled(TaskUnscheduled(taskID: taskID)), log: log + events))
    return events + syncPlanEntry(of: taskID, from: day, log: log + events)
  }

  /// Takes the open task `taskID` off `date`: its blocks there go. If it was planned for that day, or has no block
  /// there (it is on the day by being planned, as a leftover of an earlier one), it is planned for no day. A task
  /// that is not on the day writes nothing.
  public func removeFromDay(taskID: TaskID, on date: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard state.openTasks.contains(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    var events = removeBlocks(ofTask: taskID, on: date, log: log)
    if let planned = state.scheduledDate(of: taskID), planned == date || events.isEmpty {
      events += try unschedule(taskID: taskID, log: log + events)
    }
    return events
  }

  /// Sets the order of the context's plan for `date`. Every task must be open in the context. Setting the order
  /// the plan already has writes nothing.
  public func orderPlan(
    of contextID: ContextID,
    on date: CalendarDate,
    as taskIDs: [TaskID],
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    let open = Set(state.context(contextID).openTasks.map(\.id))
    if let missing = taskIDs.first(where: { !open.contains($0) }) { throw .noOpenTask(missing.rawValue) }
    var seen = Set<TaskID>()
    let ordered = taskIDs.filter { seen.insert($0).inserted }
    guard (state.manualOrder(in: contextID, on: date) ?? []) != ordered else { return [] }
    let event = DayPlanOrdered(contextID: contextID, date: date, taskIDs: ordered)
    return [envelope(EventID(ids.next()), .dayPlanOrdered(event), log: log)]
  }

  /// Plans the task for `date` if it is not yet, and sets the minute after midnight it starts at there, or with
  /// `nil` clears it. The start is its first block on the day: a task with none is given one as long as its estimate
  /// (the context's default while it has none), and clearing the start takes its blocks off the day. Setting the
  /// start it has writes nothing.
  public func setStart(
    taskID: TaskID,
    on date: CalendarDate,
    minute: Int?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    if let minute, !(0..<DayHours.latest).contains(minute) { throw .invalidHours }
    let before = libraryState(from: log)
    guard let minute else {
      var events = removeBlocks(ofTask: taskID, on: date, log: log)
      if before.hasLegacyStart(of: taskID, on: date) {
        events.append(envelope(EventID(ids.next()), .taskStartSet(.cleared(taskID, on: date)), log: log + events))
      }
      return events
    }
    var events: [EventEnvelope] = []
    if before.blocks(of: taskID, on: date).isEmpty, before.scheduledDate(of: taskID) != date {
      events = try plan(taskID: taskID, on: date, leavingBlocks: true, log: log)
    }
    let state = libraryState(from: log + events)
    guard let task = state.openTasks.first(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    if let first = state.blocks(of: taskID, on: date).first(where: { !$0.isDone }) {
      guard first.start != minute else { return events }
      let length = first.end - first.start
      events += try updateBlock(
        first.id, title: "", start: minute, end: min(minute + length, DayHours.latest), log: log + events)
      return events
    }
    if state.hasLegacyStart(of: taskID, on: date) {
      events.append(envelope(EventID(ids.next()), .taskStartSet(.cleared(taskID, on: date)), log: log + events))
    }
    let length = task.estimate ?? state.settings(for: task.contextID).defaultEstimateMinutes
    let open = state.blocks(of: taskID).filter { !$0.block.isDone }
    if open.count == 1, let stray = open.first, let place = state.block(stray.block.id) {
      // A task with one open block: the one it has on another day comes to this day.
      let moved = BlockSet(
        blockID: stray.block.id, contextID: place.contextID, date: date, start: minute,
        end: min(minute + length, DayHours.latest), taskID: taskID, title: nil)
      events.append(envelope(EventID(ids.next()), .blockSet(moved), log: log + events))
      return events
    }
    events += try addBlock(
      forTask: taskID, on: date, start: minute, end: min(minute + length, DayHours.latest), log: log + events)
    return events
  }

  /// Hands the open task `taskID` to `name` on the day `since`, to come back on `followUp` if there is one. A task
  /// that waits is multiple, so it is made so, and the entry `waiting for <name>` is added to its list, ticked on
  /// `since`, unless it was already waiting for `name` (a new follow-up day is no new wait). Handing it over on the
  /// same terms again writes nothing.
  public func delegate(
    taskID: TaskID,
    to name: String,
    since: CalendarDate,
    followUp: CalendarDate?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let name = try Self.named(name)
    let state = libraryState(from: log)
    guard state.openTasks.contains(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    let delegation = Delegation(to: name, since: since, followUpDate: followUp)
    guard state.delegation(of: taskID) != delegation else { return [] }
    let event = TaskDelegated(taskID: taskID, to: name, since: since, followUpDate: followUp)
    var events = [envelope(EventID(ids.next()), .taskDelegated(event), log: log)]
    events += syncPlanEntry(of: taskID, from: state.scheduledDate(of: taskID), log: log + events)
    if state.delegation(of: taskID)?.person != name {
      events += try recordWait("waiting for \(name)", of: taskID, on: since, log: log + events)
    }
    return events
  }

  /// The events that add the ticked entry `text` dated `day`, with no minutes: what a wait, and its end, leave on
  /// the task's list.
  private func recordWait(_ text: String, of taskID: TaskID, on day: CalendarDate, log: [EventEnvelope])
    throws(CommandError) -> [EventEnvelope]
  {
    try addEntry(taskID: taskID, text: text, isDone: true, date: day, log: log)
  }

  /// Takes the delegated task `taskID` back on the day `today`, and adds the entry
  /// `stopped waiting for <name>` to its list, ticked on `today`. A task that is not delegated writes nothing.
  public func reclaim(taskID: TaskID, on today: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard state.openTasks.contains(where: { $0.id == taskID }) else { throw .noOpenTask(taskID.rawValue) }
    guard let delegation = state.delegation(of: taskID) else { return [] }
    var events = [envelope(EventID(ids.next()), .taskReclaimed(TaskReclaimed(taskID: taskID)), log: log)]
    events += try recordWait("stopped waiting for \(delegation.person)", of: taskID, on: today, log: log + events)
    return events
  }

  /// Gives up the open task `taskID`: it leaves every list without being completed.
  public func drop(taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    guard libraryState(from: log).openTasks.contains(where: { $0.id == taskID }) else {
      throw .noOpenTask(taskID.rawValue)
    }
    return [envelope(EventID(ids.next()), .taskDropped(TaskDropped(taskID: taskID)), log: log)]
  }

  /// Takes the open task `taskID` off its day and gives it the someday priority. A task that repeats stops: a
  /// task not committed to has no next one.
  public func sendToSomeday(taskID: TaskID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    var events = try takeOffDay(taskID: taskID, log: log)
    events += try prioritize(taskID: taskID, as: .someday, log: log + events)
    if libraryState(from: log).repeatRule(of: taskID) != nil {
      let stopped = TaskRepeatSet(taskID: taskID, rule: nil)
      events.append(envelope(EventID(ids.next()), .taskRepeatSet(stopped), log: log + events))
    }
    return events
  }
}
