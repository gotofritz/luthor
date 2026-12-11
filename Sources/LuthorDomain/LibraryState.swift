/// A context as the context switcher lists it.
public struct ContextItem: Equatable, Sendable, Codable {
  public let id: ContextID
  public let name: String

  public init(id: ContextID, name: String) {
    self.id = id
    self.name = name
  }
}

public struct TaskItem: Equatable, Sendable, Codable {
  public let id: TaskID
  public internal(set) var title: String
  public internal(set) var contextID: ContextID
  /// The item the task is filed in; `nil` while it is top-level.
  public internal(set) var parentID: TaskID?
  /// How much the task matters; `nil` until it is given one.
  public internal(set) var priority: Priority?
  /// Minutes the task is expected to take; `nil` until it is given one.
  public internal(set) var estimate: Int?
  /// Plain-text notes; `nil` until it is given some.
  public internal(set) var notes: String?
  /// The day the task was captured; `nil` for one captured before cards showed it.
  public let createdOn: CalendarDate?
  /// How the item hands out its next actions once it is a project; `nil` for a task.
  public internal(set) var kind: ProjectKind?
  /// Whether the task is one piece of work, one job in several parts or one standing piece of work.
  public internal(set) var mode: TaskMode
  /// The list of the task: its steps, its history or plain information, in the order they were added.
  public internal(set) var entries: [TaskEntry]

  public init(
    id: TaskID,
    title: String,
    contextID: ContextID,
    parentID: TaskID? = nil,
    priority: Priority? = nil,
    estimate: Int? = nil,
    notes: String? = nil,
    createdOn: CalendarDate? = nil,
    kind: ProjectKind? = nil,
    mode: TaskMode = .standalone,
    entries: [TaskEntry] = []
  ) {
    self.id = id
    self.title = title
    self.contextID = contextID
    self.parentID = parentID
    self.priority = priority
    self.estimate = estimate
    self.notes = notes
    self.createdOn = createdOn
    self.kind = kind
    self.mode = mode
    self.entries = entries
  }

  /// Not yet clarified: no priority, no estimate and no parent.
  var isClarified: Bool {
    priority != nil || estimate != nil || parentID != nil
  }
}

/// Where an item stands. Completing or dropping a project takes the items open in it along; they come back
/// with it.
enum ItemStatus: Equatable, Sendable, Codable {
  case open
  /// Done; `with` is the project whose completion took it along, `nil` if it was completed itself.
  case completed(with: TaskID?)
  /// Given up; `with` is the project whose drop took it along, `nil` if it was dropped itself.
  case dropped(with: TaskID?)

  var isOpen: Bool {
    self == .open
  }

  var isDropped: Bool {
    if case .dropped = self { return true }
    return false
  }

  /// Whether the item was completed or dropped itself, so it can be reopened on its own.
  var isReopenable: Bool {
    self == .completed(with: nil) || self == .dropped(with: nil)
  }

  /// Whether the completion or drop of the item `root` took this one along.
  func wasTaken(by root: TaskID) -> Bool {
    self == .completed(with: root) || self == .dropped(with: root)
  }
}

/// An item and where it stands.
struct StoredItem: Equatable, Sendable, Codable {
  var item: TaskItem
  var status: ItemStatus
}

/// The state of every context. Items are reachable only through `context(_:)`, which names the context: isolation
/// between contexts is a rule of the domain, not a filter in the UI.
public struct LibraryState: Equatable, Sendable, Codable {
  /// The default context, then the others in creation order.
  public internal(set) var contexts = [ContextItem(id: .default, name: "Default")]
  /// The contexts that were deleted: events that still name one are ignored.
  var deletedContexts: Set<ContextID> = []
  /// Every item that exists, open, completed or dropped. Tasks and projects are the same thing: an item with
  /// `kind` set is a project.
  var items: [TaskID: StoredItem] = [:]
  /// The IDs of the items that exist, in capture order.
  var order: [TaskID] = []
  /// The items filed in each project, in the order they were filed: the open ones, and while the project is
  /// completed or dropped also those it took along.
  var filed: [TaskID: [TaskID]] = [:]
  /// The completed and dropped items, in the order they were; an item comes before those it took along.
  var finishedOrder: [TaskID] = []
  /// The day each completed item was done on, when the log says; a dropped item or an older completion is not here.
  var completedDays: [TaskID: CalendarDate] = [:]
  /// The position each item was captured at, so a reopened item goes back to its place among the others.
  var captureOrder: [TaskID: Int] = [:]
  /// Global setting values, by key; a key not here falls back to its built-in default.
  var globalSettingValues: [SettingKey: String] = [:]
  /// The tips, `nil` while no tip event has changed the welcome tip the library starts with.
  var tipItems: [TipItem]?
  /// Per-context setting overrides; a key not here for a context falls back to the global value.
  var contextSettingOverrides: [ContextID: [SettingKey: String]] = [:]
  /// The day each open task is planned for; a task not here is planned for no day.
  var scheduledDates: [TaskID: CalendarDate] = [:]
  /// The events replay ignored, by reason. Part of the state, so replaying the same events counts the same.
  public internal(set) var ignoredEvents: [IgnoredReason: Int] = [:]
  /// The open tasks handed to someone else.
  var delegations: [TaskID: Delegation] = [:]
  /// The due date of each task that has one. Completing a task keeps it, so reopening brings it back.
  var dueDates: [TaskID: DueDate] = [:]
  var deferDates: [TaskID: CalendarDate] = [:]
  /// How each task that repeats does so. Completing a task keeps its rule, as it does its due date.
  var repeatRules: [TaskID: RepeatRule] = [:]
  /// The open and completed tasks that come back, once done, to a pool to be pulled into a day, with no date.
  var adHocTasks: Set<TaskID> = []
  /// Every tag of every context, in creation order.
  var tagItems: [TagItem] = []
  /// The tags each open or completed task carries. A task with none is not here.
  var taskTags: [TaskID: Set<TagID>] = [:]
  /// The intervals, and the days, of the weekly project review.
  var projectReviews = ProjectReviewRecords()
  /// The manual order of each context's plan for a day, as last set.
  var dayOrders: [DayKey: [TaskID]] = [:]
  /// The minute a planned task starts at, with the day it was set for.
  var taskStarts: [TaskID: TaskStart] = [:]
  /// The blocks of untracked time on days.
  var dayBlocks: [BlockID: PlacedBlock] = [:]
  /// The events imported from calendars.
  var importedEventStore: [ImportedEventKey: ImportedEvent] = [:]
  /// The task each imported event is matched to. An event with none is an external commitment.
  var eventMatches: [ImportedEventKey: TaskID] = [:]
  /// The task each step was split off from.
  var splitOrigins: [TaskID: TaskID] = [:]
  /// What the daily review looks back on: logged time, reviewed days, and the day each completed task was
  /// planned for.
  var reviewRecords = ReviewRecords()

  /// The open tasks and projects, the completed and dropped ones, of one context; empty for a context that does not
  /// exist.
  public func context(_ contextID: ContextID) -> ContextState {
    ContextState(
      id: contextID,
      openTasks: openTasks.filter { $0.contextID == contextID },
      projects: projects.filter { $0.contextID == contextID },
      completedTasks: completedTasks.filter { $0.item.contextID == contextID },
      completedProjects: completedProjects.filter { $0.item.contextID == contextID }
    )
  }

  /// The context with this name, ignoring case.
  public func context(named name: String) -> ContextItem? {
    contexts.first { $0.name.lowercased() == name.lowercased() }
  }

  /// Builds state from events in any arrival order. Duplicates (same event ID) apply once.
  public static func replay(_ events: [EventEnvelope]) -> LibraryState {
    var state = LibraryState()
    var seen = Set<EventID>()
    for event in events.sorted(by: EventEnvelope.replayOrder) where seen.insert(event.id).inserted {
      state.apply(event.payload)
    }
    return state
  }

  /// The events replay applied, in replay order, leaving out duplicates and those it set aside (an event that named
  /// something missing, or not allowed where it was): the ones with an effect on the state.
  public static func appliedEvents(in events: [EventEnvelope]) -> [EventEnvelope] {
    var state = LibraryState()
    var seen = Set<EventID>()
    var applied: [EventEnvelope] = []
    for event in events.sorted(by: EventEnvelope.replayOrder) where seen.insert(event.id).inserted {
      let ignoredBefore = state.ignoredEventCount
      state.apply(event.payload)
      if state.ignoredEventCount == ignoredBefore { applied.append(event) }
    }
    return applied
  }

  /// Applies events that come after everything applied so far, as the commands' own new events do (they carry
  /// the highest Lamport counter), in replay order. Events from elsewhere that may sort earlier need `replay`.
  public mutating func append(_ events: [EventEnvelope]) {
    for event in events.sorted(by: EventEnvelope.replayOrder) {
      apply(event.payload)
    }
  }

  mutating func apply(_ payload: EventPayload) {
    switch payload {
    case .taskCaptured(let captured):
      capture(captured)
    case .taskCompleted(let completed):
      complete(completed.taskID, on: completed.completedOn)
    case .completionDated(let dated):
      date(dated.taskID, completedOn: dated.completedOn)
    case .taskReopened(let reopened):
      reopen(reopened.taskID)
    case .taskRenamed, .taskNoted, .taskKindChanged, .taskModeSet, .entrySet, .entryRemoved:
      applyCardEdit(payload)
    case .taskMoved(let moved):
      move(moved)
    case .contextCreated(let created):
      create(created)
    case .contextRenamed(let renamed):
      rename(renamed)
    case .contextDeleted(let deleted):
      delete(deleted)
    case .taskMovedToContext(let moved):
      move(moved.taskID, toContext: moved.contextID)
    case .taskPrioritized(let prioritized):
      prioritize(prioritized.taskID, as: prioritized.priority)
    case .taskEstimated(let estimated):
      estimate(estimated.taskID, as: estimated.minutes)
    case .settingChanged(let changed):
      change(changed)
    case .taskDropped(let dropped):
      drop(dropped.taskID)
    case .dayPlanOrdered, .dayCapacitySet, .dayHoursSet, .taskStartSet, .dayBlockSet, .dayBlockRemoved, .blockSet,
      .blockRemoved, .blockTicked, .taskDueSet,
      .taskDeferUntilSet, .taskUnscheduled, .taskReclaimed, .taskSessionSet, .taskSessionRemoved,
      .taskScheduled, .taskDelegated, .calendarEventImported, .calendarEventRemoved, .calendarEventMatched,
      .calendarEventUnmatched:
      applyPlanning(payload)
    case .tagCreated, .taskTagged, .taskUntagged, .tagDeleted:
      applyTagEvent(payload)
    case .taskTimeLogged, .unplannedTimeLogged, .dayReviewed:
      applyReview(payload)
    case .reviewDefaultSet, .reviewIntervalSet, .reviewDateSet, .taskReviewed,
      .reviewDatesRestored:
      applyProjectReview(payload)
    case .taskRepeatSet, .taskRecurred, .taskAdHocSet, .taskRecycled:
      applyRepeat(payload)
    case .taskDuplicated, .taskSplitOff, .taskDeleted, .childrenOrdered:
      applyStructure(payload)
    case .tipSet, .tipRemoved, .tipShown, .tipsRewound:
      applyTipEvent(payload)
    }
  }

  func hasContext(_ contextID: ContextID) -> Bool {
    contexts.contains { $0.id == contextID }
  }

  /// Ignores a context that already exists.
  private mutating func create(_ created: ContextCreated) {
    guard !hasContext(created.contextID) else { return ignore(.alreadyExists) }
    contexts.append(ContextItem(id: created.contextID, name: created.name))
  }

  /// Ignores a context that does not exist.
  private mutating func rename(_ renamed: ContextRenamed) {
    guard let index = contexts.firstIndex(where: { $0.id == renamed.contextID }) else { return ignore(.contextMissing) }
    contexts[index] = ContextItem(id: renamed.contextID, name: renamed.name)
  }

  /// Ignores a dropped item.
  private mutating func prioritize(_ taskID: TaskID, as priority: Priority?) {
    updateContent(taskID) { $0.priority = priority }
  }

  /// Ignores a dropped item.
  private mutating func estimate(_ taskID: TaskID, as minutes: Int?) {
    updateContent(taskID) { $0.estimate = minutes }
  }
}
