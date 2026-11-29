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
  case noView(ViewID)
  /// The hours of a day have to start before they end, both within the day.
  case invalidHours
  /// No block of untracked time has this ID.
  case noBlock(BlockID)
  /// No session has this ID.
  case noSession(SessionID)
  /// A session needs at least a minute, starting and ending within a day.
  case invalidSession
  case duplicateViewName(String)
  /// The task and the project are in different views; only a move to the view takes a task across.
  case otherView(TaskID, TaskID)
  /// The project and the one it would be nested in are in different views.
  case projectInOtherView(TaskID, parent: TaskID)
  /// A project cannot be nested under itself or one of its own sub-projects.
  case nestedUnderItself(TaskID)
  /// A someday task is not committed to; give it another priority before planning it for a day.
  case someday(TaskID)
  /// The task is neither open nor completed: it never existed, or it was dropped or deleted.
  case unknownTask(TaskID)
  case noTag(TagID)
  /// A tip's text is blank.
  case blankTip
  case noTip(TipID)
  /// A view has a tag with this name already, in any case.
  case duplicateTagName(String)
  /// The task and the tag are in different views; a tag belongs to one view.
  case tagInOtherView(TaskID, TagID)
  /// The task does not repeat, so there is no occurrence to skip.
  case notRepeating(TaskID)
  /// The project does not exist: it never did, or it was deleted.
  case unknownProject(TaskID)
  /// The project has an open task or sub-project in it, so it cannot be made a task.
  case projectHasChildren(TaskID)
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
  private(set) var base: Base?

  public init(deviceID: DeviceID, ids: any IDGenerator) {
    self.deviceID = deviceID
    self.ids = ids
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

  /// Captures a task into the inbox of the view `viewID`. `title` may carry the quick-capture syntax
  /// (`call bank !a 15m`); its priority and estimate land on the task, same as setting them by hand.
  /// `today` is the day it is, recorded as the day the task was created.
  public func capture(
    title: String,
    in viewID: ViewID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    try requireView(viewID, in: libraryState(from: log))
    return try captureEvents(title: title, viewID: viewID, today: today, log: log).events
  }

  /// Captures a task straight into the active project `projectID`, in the project's view. `title` may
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
      title: title, viewID: project.viewID, parentID: projectID, defaults: state.defaults(forNewTaskUnder: projectID),
      today: today, log: log
    ).events
  }

  /// Completes the open task with exactly this ID. If it repeats, the next task follows in the same command,
  /// due by the rule as of `today`, the day it is done.
  public func complete(taskID: TaskID, today: CalendarDate? = nil, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard state.isOpen(taskID) else { throw .noOpenTask(taskID.rawValue) }
    let completion = [
      envelope(EventID(ids.next()), .taskCompleted(TaskCompleted(taskID: taskID, completedOn: today)), log: log)
    ]
    return completion + recurrence(of: taskID, on: today, state: state, log: log + completion)
  }

  /// Creates a top-level project in the view `viewID`, with the priority and estimate settings give new ones;
  /// `today` is recorded as the day it was created.
  public func createProject(
    title: String,
    kind: ProjectKind,
    in viewID: ViewID,
    today: CalendarDate? = nil,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let title = try Self.named(title)
    let state = libraryState(from: log)
    try requireView(viewID, in: state)
    let eventID = EventID(ids.next())
    let taskID = TaskID(ids.next())
    let created = TaskCaptured(taskID: taskID, title: title, viewID: viewID, createdOn: today, kind: kind)
    let events = [envelope(eventID, .taskCaptured(created), log: log)]
    return try events
      + defaultEvents(of: taskID, state.defaults(forNewProjectUnder: nil, in: viewID), log: log + events)
  }

  /// Creates a project inside the active project `parentID`, in the parent's view.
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
      taskID: TaskID(ids.next()), title: title, viewID: parent.viewID, createdOn: today, parentID: parentID,
      kind: kind)
    return [envelope(eventID, .taskCaptured(created), log: log)]
  }

  /// Nests the open project `projectID` in the open project `parentID` of its view; with no parent,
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
      guard parent.viewID == project.viewID else { throw .projectInOtherView(projectID, parent: parentID) }
      guard !state.subtree(of: projectID).contains(parentID) else { throw .nestedUnderItself(projectID) }
    }
    guard project.parentID != parentID else { return [] }
    let moved = TaskMoved(taskID: projectID, parentID: parentID)
    return [envelope(EventID(ids.next()), .taskMoved(moved), log: log)]
  }

  public func createView(name: String, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let name = try Self.named(name)
    try requireUnique(name, in: libraryState(from: log))
    let eventID = EventID(ids.next())
    return [envelope(eventID, .viewCreated(ViewCreated(viewID: ViewID(ids.next()), name: name)), log: log)]
  }

  public func renameView(_ viewID: ViewID, to name: String, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let name = try Self.named(name)
    let state = libraryState(from: log)
    try requireView(viewID, in: state)
    try requireUnique(name, except: viewID, in: state)
    return [envelope(EventID(ids.next()), .viewRenamed(ViewRenamed(viewID: viewID, name: name)), log: log)]
  }

  /// Takes the open task `taskID` across to the view `viewID`, into its inbox. Moving a task into the
  /// view it is in writes nothing.
  public func move(taskID: TaskID, toView viewID: ViewID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope]
  {
    let state = libraryState(from: log)
    guard let task = state.openItem(taskID) else { throw .noOpenTask(taskID.rawValue) }
    try requireView(viewID, in: state)
    guard task.viewID != viewID else { return [] }
    return [envelope(EventID(ids.next()), .taskMovedToView(TaskMovedToView(taskID: taskID, viewID: viewID)), log: log)]
  }

  /// Takes the active project `projectID` and its open tasks across to the view `viewID`. Moving a
  /// project into the view it is in writes nothing.
  public func move(
    projectID: TaskID,
    toView viewID: ViewID,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    let project = try activeProject(projectID, in: state)
    try requireView(viewID, in: state)
    guard project.viewID != viewID else { return [] }
    let moved = TaskMovedToView(taskID: projectID, viewID: viewID)
    return [envelope(EventID(ids.next()), .taskMovedToView(moved), log: log)]
  }

  /// Files the open task `taskID` into the active project `projectID`, which must be in the task's view; with no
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
      guard task.viewID == project.viewID else { throw .otherView(taskID, projectID) }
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
  /// estimate it has writes nothing.
  public func estimate(taskID: TaskID, as minutes: Int?, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    guard let task = libraryState(from: log).openItem(taskID) else {
      throw .noOpenTask(taskID.rawValue)
    }
    guard task.estimate != minutes else { return [] }
    let estimated = TaskEstimated(taskID: taskID, minutes: minutes)
    return [envelope(EventID(ids.next()), .taskEstimated(estimated), log: log)]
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

  /// Overrides a setting for the view `viewID`, or with `nil` clears the override back to the global
  /// value. Setting it to the value it already has writes nothing.
  public func changeSetting(
    _ key: SettingKey,
    to value: String?,
    for viewID: ViewID,
    log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    try requireView(viewID, in: state)
    guard state.overrideValue(key, in: viewID) != value else { return [] }
    let changed = SettingChanged(key: key, value: value, viewID: viewID)
    return [envelope(EventID(ids.next()), .settingChanged(changed), log: log)]
  }

  /// Sets the default view; nothing reads it since the CLI was removed. The view must exist.
  public func setDefaultView(_ viewID: ViewID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    try requireView(viewID, in: libraryState(from: log))
    return try changeSetting(.defaultViewID, to: viewID.rawValue, log: log)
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

  func requireView(_ viewID: ViewID, in state: LibraryState) throws(CommandError) {
    guard state.hasView(viewID) else { throw .noView(viewID) }
  }

  /// Throws unless no view but `viewID` has this name, in any case.
  private func requireUnique(_ name: String, except viewID: ViewID? = nil, in state: LibraryState) throws(CommandError)
  {
    if let existing = state.view(named: name), existing.id != viewID { throw .duplicateViewName(name) }
  }

  /// Captures `raw` (parsed for its quick-capture tags) into `viewID`, filed in `parentID` if there is one, with
  /// a `TaskPrioritized` and/or a `TaskEstimated` event appended: the tags' where they carry one, else `defaults`.
  private func captureEvents(
    title raw: String,
    viewID: ViewID,
    parentID: TaskID? = nil,
    defaults: ItemDefaults = .none,
    today: CalendarDate?,
    log: [EventEnvelope]
  ) throws(CommandError) -> (events: [EventEnvelope], taskID: TaskID) {
    let parsed = QuickCapture.parse(raw)
    let title = try Self.named(parsed.title)
    let eventID = EventID(ids.next())
    let taskID = TaskID(ids.next())
    let captured = TaskCaptured(taskID: taskID, title: title, viewID: viewID, createdOn: today, parentID: parentID)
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
    EventEnvelope(id: id, deviceID: deviceID, lamport: lastLamport(of: log) + 1, payload: payload)
  }
}
