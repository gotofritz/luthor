/// Source of unique IDs for new events and tasks. Injected so tests stay deterministic.
public protocol IDGenerator {
  func next() -> String
}

public enum CommandError: Error, Equatable {
  case blankTitle
  case noOpenTask(String)
  case noActiveProject(TaskID)
  /// The task is open, or was completed along with its project, so it cannot be reopened on its own.
  case noCompletedTask(TaskID)
  /// The project is active, or was completed along with another, so it cannot be reopened on its own.
  case noCompletedProject(TaskID)
  case noContext(ContextID)
  /// The hours of a day have to start before they end, both within the day.
  case invalidHours
  /// No block of untracked time has this ID.
  case noBlock(BlockID)
  /// A standalone task has one open block at most; more is for a task in steps or a series.
  case standaloneHasBlock(TaskID)
  case duplicateContextName(String)
  /// The only context left cannot be deleted.
  case lastContext
  /// The task and the project are in different contexts; only a move to the context takes a task across.
  case otherContext(TaskID, TaskID)
  /// The project and the one it would be nested in are in different contexts.
  case projectInOtherContext(TaskID, parent: TaskID)
  /// A project cannot be nested under itself or one of its own sub-projects.
  case nestedUnderItself(TaskID)
  /// A someday task is not committed to; give it another priority before planning it for a day.
  case someday(TaskID)
  /// The task is neither open nor completed: it never existed, or it was dropped or deleted.
  case unknownTask(TaskID)
  /// No imported event with this identity is held.
  case noImportedEvent(ImportedEventKey)
  case noTag(TagID)
  /// A tip's text is blank.
  case blankTip
  case noTip(TipID)
  /// A context has a tag with this name already, in any case.
  case duplicateTagName(String)
  /// The task and the tag are in different contexts; a tag belongs to one context.
  case tagInOtherContext(TaskID, TagID)
  /// The task does not repeat, so there is no occurrence to skip.
  case notRepeating(TaskID)
  /// The project does not exist: it never did, or it was deleted.
  case unknownProject(TaskID)
  /// The project has an open task or sub-project in it, so it cannot be made a task.
  case projectHasChildren(TaskID)
  /// The task has no due date, so a time of day has nothing to go with.
  case noDueDate(TaskID)
  /// An entry's text is blank.
  case blankEntry
  /// An entry's minutes are below zero.
  case negativeMinutes
  /// The task has no entry with this ID.
  case noEntry(EntryID)
}

/// Turns user intentions into new events, given the current log.
///
/// A caller that holds the state of the log already (the view model) binds it with `after(_:lamport:)` and passes
/// only the events written since as `log`, usually none; the commands then neither re-read nor replay the log.
public struct Commands {
  /// The state and highest Lamport counter of the log as of the events a command is given.
  struct Base {
    let state: LibraryState
    let lamport: UInt64
  }

  let deviceID: DeviceID
  let ids: any IDGenerator
  /// Stamps each new event with the time it was written; without one, events carry no time.
  let clock: (any WallClock)?
  private(set) var base: Base?

  public init(deviceID: DeviceID, ids: any IDGenerator, clock: (any WallClock)? = nil) {
    self.deviceID = deviceID
    self.ids = ids
    self.clock = clock
  }

  /// These commands, taking `state` (whose highest Lamport counter is `lamport`) as the log before any `log`
  /// argument: that argument holds only the events after it, so a command costs what it changes, not the log's size.
  public func after(_ state: LibraryState, lamport: UInt64) -> Commands {
    var bound = self
    bound.base = Base(state: state, lamport: lamport)
    return bound
  }

  /// The state of the log: replayed whole, or the bound state with the events of `log` applied after it.
  func libraryState(from log: [EventEnvelope]) -> LibraryState {
    guard var state = base?.state else { return LibraryState.replay(log) }
    state.append(log)
    return state
  }

  func lastLamport(of log: [EventEnvelope]) -> UInt64 {
    log.reduce(base?.lamport ?? 0) { max($0, $1.lamport) }
  }

  /// Captures a task into the inbox of the context `contextID`. `title` may carry the quick-capture syntax
  /// (`call bank !a 15m`); its priority and estimate land on the task, same as setting them by hand.
  /// `today` is the day it is, recorded as the day the task was created.
  public func capture(
    title: String,
    in contextID: ContextID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    try requireContext(contextID, in: libraryState(from: log))
    return try captureEvents(title: title, contextID: contextID, today: today, log: log).events
  }

  /// Captures a task straight into the active project `projectID`, in the project's context. `title` may
  /// carry the quick-capture syntax, as `capture(title:in:log:)` does.
  public func capture(
    title: String,
    into projectID: TaskID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let project = try activeProject(projectID, in: state)
    return try captureEvents(
      title: title, contextID: project.contextID, parentID: projectID,
      defaults: state.defaults(forNewTaskUnder: projectID),
      today: today, log: log
    ).events
  }

  /// Completes the open task with exactly this ID. A series stays open and logs an entry for `today`, with the
  /// times of its block or of `atMinute`, and the `minutes` it took if given (see `occurrenceTimes`). A project that repeats is followed by the next one in the
  /// same command, due by the rule as of `today`, the day it is done.
  public func complete(
    taskID: TaskID, today: CalendarDate? = nil, atMinute: Int? = nil, minutes: Int? = nil, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    if state.isMultiple(taskID) {
      let times = try occurrenceTimes(of: taskID, on: today, atMinute: atMinute, minutes: minutes, in: state)
      return try finishOccurrence(of: taskID, on: today, times: times, state: state, log: log)
    }
    return try finish(taskID: taskID, today: today, log: log)
  }

  /// Creates a top-level project in the context `contextID`, with the priority and estimate settings give new ones;
  /// `today` is recorded as the day it was created.
  public func createProject(
    title: String,
    kind: ProjectKind,
    in contextID: ContextID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let title = try Self.named(title)
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    let eventID = EventID(ids.next())
    let taskID = TaskID(ids.next())
    let created = TaskCaptured(taskID: taskID, title: title, contextID: contextID, createdOn: today, kind: kind)
    let events = [envelope(eventID, .taskCaptured(created), log: log)]
    return try events
      + defaultEvents(of: taskID, state.defaults(forNewProjectUnder: nil, in: contextID), log: log + events)
  }

  /// Creates a project inside the active project `parentID`, in the parent's context.
  public func createProject(
    title: String,
    kind: ProjectKind,
    under parentID: TaskID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let title = try Self.named(title)
    let parent = try activeProject(parentID, in: libraryState(from: log))
    let eventID = EventID(ids.next())
    let created = TaskCaptured(
      taskID: TaskID(ids.next()), title: title, contextID: parent.contextID, createdOn: today, parentID: parentID,
      kind: kind)
    return [envelope(eventID, .taskCaptured(created), log: log)]
  }

  /// Nests the open project `projectID` in the open project `parentID` of its context; with no parent,
  /// makes it top-level. Nesting a project where it already is writes nothing.
  public func move(
    projectID: TaskID,
    under parentID: TaskID?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let project = try activeProject(projectID, in: state)
    if let parentID {
      let parent = try activeProject(parentID, in: state)
      guard parent.contextID == project.contextID else { throw .projectInOtherContext(projectID, parent: parentID) }
      guard !state.subtree(of: projectID).contains(parentID) else { throw .nestedUnderItself(projectID) }
    }
    guard project.parentID != parentID else { return [] }
    let moved = TaskMoved(taskID: projectID, parentID: parentID)
    return [envelope(EventID(ids.next()), .taskMoved(moved), log: log)]
  }

  /// Takes the open task `taskID` across to the context `contextID`, into its inbox. Moving a task into the
  /// context it is in writes nothing.
  public func move(taskID: TaskID, toContext contextID: ContextID, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    try requireContext(contextID, in: state)
    guard task.contextID != contextID else { return [] }
    let moved = TaskMovedToContext(taskID: taskID, contextID: contextID)
    return [envelope(EventID(ids.next()), .taskMovedToContext(moved), log: log)]
  }

  /// Takes the active project `projectID` and its open tasks across to the context `contextID`. Moving a
  /// project into the context it is in writes nothing.
  public func move(
    projectID: TaskID,
    toContext contextID: ContextID,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let project = try activeProject(projectID, in: state)
    try requireContext(contextID, in: state)
    guard project.contextID != contextID else { return [] }
    let moved = TaskMovedToContext(taskID: projectID, contextID: contextID)
    return [envelope(EventID(ids.next()), .taskMovedToContext(moved), log: log)]
  }

  /// Files the open task `taskID` into the active project `projectID`, which must be in the task's context; with no
  /// project, takes it out of its project. Filing a task where it already is writes nothing.
  public func move(
    taskID: TaskID,
    to projectID: TaskID?,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    if let projectID {
      let project = try activeProject(projectID, in: state)
      guard task.contextID == project.contextID else { throw .otherContext(taskID, projectID) }
    }
    guard task.parentID != projectID else { return [] }
    let moved = TaskMoved(taskID: taskID, parentID: projectID)
    return [envelope(EventID(ids.next()), .taskMoved(moved), log: log)]
  }

  /// Gives the open task `taskID` a priority, or with `nil` clears it. Giving a task the priority it has
  /// writes nothing.
  public func prioritize(taskID: TaskID, as priority: Priority?, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard let task = libraryState(from: log).openItem(taskID) else {
      throw .noOpenTask(taskID.rawValue)
    }
    guard task.priority != priority else { return [] }
    let prioritized = TaskPrioritized(taskID: taskID, priority: priority)
    return [envelope(EventID(ids.next()), .taskPrioritized(prioritized), log: log)]
  }

  /// Gives the open task `taskID` an estimate in minutes, or with `nil` clears it. Giving a task the
  /// estimate it has writes nothing. The blocks of the task follow it (see `resizeBlocks`); `today` is the day
  /// from which a series or a task in steps has its open blocks resized, all of them if it is `nil`.
  public func estimate(taskID: TaskID, as minutes: Int?, today: CalendarDate? = nil, log: [EventEnvelope])
    throws(CommandError) -> [EventEnvelope]
  {
    guard let task = libraryState(from: log).openItem(taskID) else {
      throw .noOpenTask(taskID.rawValue)
    }
    guard task.estimate != minutes else { return [] }
    let estimated = TaskEstimated(taskID: taskID, minutes: minutes)
    var events = [envelope(EventID(ids.next()), .taskEstimated(estimated), log: log)]
    events += resizeBlocks(ofTask: taskID, from: today, log: log + events)
    return events
  }

  /// Changes a global setting, or with `nil` clears it back to the built-in default. Setting it to the
  /// value it already has writes nothing.
  public func changeSetting(_ key: SettingKey, to value: String?, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard libraryState(from: log).globalSettingValue(key) != value else { return [] }
    let changed = SettingChanged(key: key, value: value)
    return [envelope(EventID(ids.next()), .settingChanged(changed), log: log)]
  }

  /// Overrides a setting for the context `contextID`, or with `nil` clears the override back to the global
  /// value. Setting it to the value it already has writes nothing.
  public func changeSetting(
    _ key: SettingKey,
    to value: String?,
    for contextID: ContextID,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    try requireContext(contextID, in: state)
    guard state.overrideValue(key, in: contextID) != value else { return [] }
    let changed = SettingChanged(key: key, value: value, contextID: contextID)
    return [envelope(EventID(ids.next()), .settingChanged(changed), log: log)]
  }

  /// Sets the default context; nothing reads it since the CLI was removed. The context must exist.
  public func setDefaultContext(_ contextID: ContextID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    try requireContext(contextID, in: libraryState(from: log))
    return try changeSetting(.defaultContextID, to: contextID.rawValue, log: log)
  }

  /// Completes the open project `projectID` with what is open in it, as `complete` does a task. If it repeats,
  /// the next project follows in the same command, holding a copy of its tasks.
  public func completeProject(
    _ projectID: TaskID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    try requireActive(projectID, log: log)
    return try complete(taskID: projectID, today: today, log: log)
  }

  private func requireActive(_ projectID: TaskID, log: [EventEnvelope]) throws(CommandError) {
    _ = try activeProject(projectID, in: libraryState(from: log))
  }

  func activeProject(_ projectID: TaskID, in state: LibraryState) throws(CommandError) -> Project {
    guard let item = state.openItem(projectID) else { throw .noActiveProject(projectID) }
    return state.project(item)
  }

  func requireContext(_ contextID: ContextID, in state: LibraryState) throws(CommandError) {
    guard state.hasContext(contextID) else { throw .noContext(contextID) }
  }

  /// Captures `raw` (parsed for its quick-capture tags) into `contextID`, filed in `parentID` if there is one, with
  /// a `TaskPrioritized` and/or a `TaskEstimated` event appended: the tags' where they carry one, else `defaults`.
  private func captureEvents(
    title raw: String,
    contextID: ContextID,
    parentID: TaskID? = nil,
    defaults: ItemDefaults = .none,
    today: CalendarDate?,
    log: [EventEnvelope]
  ) throws(CommandError) -> (events: [EventEnvelope], taskID: TaskID) {
    let parsed = QuickCapture.parse(raw)
    let title = try Self.named(parsed.title)
    let eventID = EventID(ids.next())
    let taskID = TaskID(ids.next())
    let captured = TaskCaptured(
      taskID: taskID, title: title, contextID: contextID, createdOn: today, parentID: parentID)
    var events = [envelope(eventID, .taskCaptured(captured), log: log)]
    let given = ItemDefaults(
      priority: parsed.priority ?? defaults.priority, estimate: parsed.estimateMinutes ?? defaults.estimate)
    events += try defaultEvents(of: taskID, given, log: log + events)
    return (events, taskID)
  }

  /// The title or name without surrounding whitespace; throws if nothing is left.
  static func named(_ title: String) throws(CommandError) -> String {
    let trimmed = trimmed(title)
    guard !trimmed.isEmpty else { throw .blankTitle }
    return trimmed
  }

  /// The text without surrounding whitespace.
  static func trimmed(_ text: String) -> String {
    String(text.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
  }

  func envelope(_ id: EventID, _ payload: EventPayload, log: [EventEnvelope]) -> EventEnvelope {
    EventEnvelope(
      id: id, deviceID: deviceID, lamport: lastLamport(of: log) + 1, payload: payload, writtenAt: clock?.now())
  }
}
