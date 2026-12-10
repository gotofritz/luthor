/// Captures an item: a task, or with `kind` a project. A task gets a project the same way, by getting its
/// first child.
public struct TaskCaptured: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let title: String
  public let contextID: ContextID
  /// The day it was captured; `nil` for an item captured before cards showed it.
  public let createdOn: CalendarDate?
  /// The item it is filed in; `nil` for a top-level item, as is a parent that is not open or is in another context.
  public let parentID: TaskID?
  /// How it hands out its next actions when it is created as a project; `nil` for a task.
  public let kind: ProjectKind?

  public init(
    taskID: TaskID, title: String, contextID: ContextID, createdOn: CalendarDate? = nil, parentID: TaskID? = nil,
    kind: ProjectKind? = nil
  ) {
    self.taskID = taskID
    self.title = title
    self.contextID = contextID
    self.createdOn = createdOn
    self.parentID = parentID
    self.kind = kind
  }

  /// Events written before contexts have no `contextID`; they belong to the default context. Events written before
  /// cards showed the day have no `createdOn`.
  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    taskID = try container.decode(TaskID.self, forKey: .taskID)
    title = try container.decode(String.self, forKey: .title)
    contextID = try container.decodeIfPresent(ContextID.self, forKey: .contextID) ?? .default
    createdOn = try container.decodeIfPresent(CalendarDate.self, forKey: .createdOn)
    parentID = try container.decodeIfPresent(TaskID.self, forKey: .parentID)
    kind = try container.decodeIfPresent(ProjectKind.self, forKey: .kind)
  }
}

public enum EventPayload: Equatable, Sendable {
  case taskCaptured(TaskCaptured)
  case taskCompleted(TaskCompleted)
  case taskReopened(TaskReopened)
  case completionDated(CompletionDated)
  case taskRenamed(TaskRenamed)
  case taskNoted(TaskNoted)
  case taskKindChanged(TaskKindChanged)
  case taskMoved(TaskMoved)
  case contextCreated(ContextCreated)
  case contextRenamed(ContextRenamed)
  case contextDeleted(ContextDeleted)
  case taskMovedToContext(TaskMovedToContext)
  case taskPrioritized(TaskPrioritized)
  case taskEstimated(TaskEstimated)
  case settingChanged(SettingChanged)
  case taskScheduled(TaskScheduled)
  case taskUnscheduled(TaskUnscheduled)
  case dayPlanOrdered(DayPlanOrdered)
  case dayCapacitySet(DayCapacitySet)
  case dayHoursSet(DayHoursSet)
  case taskStartSet(TaskStartSet)
  case dayBlockSet(DayBlockSet)
  case dayBlockRemoved(DayBlockRemoved)
  case blockSet(BlockSet)
  case blockRemoved(BlockRemoved)
  case blockTicked(BlockTicked)
  case taskModeSet(TaskModeSet)
  case entrySet(EntrySet)
  case entryRemoved(EntryRemoved)
  case taskSessionSet(TaskSessionSet)
  case taskSessionRemoved(TaskSessionRemoved)
  case taskDelegated(TaskDelegated)
  case taskReclaimed(TaskReclaimed)
  case taskDropped(TaskDropped)
  case taskDueSet(TaskDueSet)
  case taskDeferUntilSet(TaskDeferUntilSet)
  case tagCreated(TagCreated)
  case taskTagged(TaskTagged)
  case taskUntagged(TaskUntagged)
  case taskTimeLogged(TaskTimeLogged)
  case unplannedTimeLogged(UnplannedTimeLogged)
  case dayReviewed(DayReviewed)
  case reviewDefaultSet(ReviewDefaultSet)
  case reviewIntervalSet(ReviewIntervalSet)
  case reviewDateSet(ReviewDateSet)
  case taskReviewed(TaskReviewed)
  case reviewDatesRestored(ReviewDatesRestored)
  case taskRepeatSet(TaskRepeatSet)
  case taskRecurred(TaskRecurred)
  case taskAdHocSet(TaskAdHocSet)
  case taskRecycled(TaskRecycled)
  case taskDuplicated(TaskDuplicated)
  case taskSplitOff(TaskSplitOff)
  case taskDeleted(TaskDeleted)
  case childrenOrdered(ChildrenOrdered)
  case tagDeleted(TagDeleted)
  case tipSet(TipSet)
  case tipRemoved(TipRemoved)
  case tipShown(TipShown)
  case tipsRewound(TipsRewound)
  case calendarEventImported(CalendarEventImported)
  case calendarEventRemoved(CalendarEventRemoved)
  case calendarEventMatched(CalendarEventMatched)
  case calendarEventUnmatched(CalendarEventUnmatched)
}

/// One entry in the event log: a payload plus the metadata replay orders by.
public struct EventEnvelope: Equatable, Sendable {
  public let id: EventID
  public let deviceID: DeviceID
  /// Lamport counter; the primary ordering key.
  public let lamport: UInt64
  public let payload: EventPayload
  /// When the event was written, by the clock of the device that wrote it. Informational: replay never reads it,
  /// and an event written without a clock, or before the field existed, has none.
  public let writtenAt: Timestamp?

  public init(id: EventID, deviceID: DeviceID, lamport: UInt64, payload: EventPayload, writtenAt: Timestamp? = nil) {
    self.id = id
    self.deviceID = deviceID
    self.lamport = lamport
    self.payload = payload
    self.writtenAt = writtenAt
  }
}

/// Completes an item. A project takes the items still open in it along, all the way down.
public struct TaskCompleted: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The day it was done on; `nil` in a log written before the day was kept.
  public let completedOn: CalendarDate?

  public init(taskID: TaskID, completedOn: CalendarDate? = nil) {
    self.taskID = taskID
    self.completedOn = completedOn
  }
}

/// Gives a completed item the day it was done on, for a completion written without one. Ignored for an item
/// that is not completed.
public struct CompletionDated: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let completedOn: CalendarDate

  public init(taskID: TaskID, completedOn: CalendarDate) {
    self.taskID = taskID
    self.completedOn = completedOn
  }
}

/// Brings a completed or dropped item back with everything its completion or drop took along. It goes back
/// into its parent if that is still open and in its context, else it is top-level.
public struct TaskReopened: Equatable, Codable, Sendable {
  public let taskID: TaskID

  public init(taskID: TaskID) {
    self.taskID = taskID
  }
}

/// How a project hands out its next actions.
public enum ProjectKind: String, Codable, Sendable {
  public init(from decoder: any Decoder) throws { self = try Self.decodeKnown(from: decoder) }

  /// Every open task can be worked on at once.
  case parallel
  /// Only the first open task can be worked on; the rest wait their turn.
  case sequential
}

/// Gives an open item another title.
public struct TaskRenamed: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let title: String

  public init(taskID: TaskID, title: String) {
    self.taskID = taskID
    self.title = title
  }
}

/// Sets the notes of an open item, or with none clears them. Notes are plain text.
public struct TaskNoted: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The notes from now on; `nil` clears them.
  public let notes: String?

  public init(taskID: TaskID, notes: String?) {
    self.taskID = taskID
    self.notes = notes
  }
}

/// Makes an open item a sequential or a parallel project. A task it is applied to becomes a project. With no
/// kind it makes a project a task again.
public struct TaskKindChanged: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let kind: ProjectKind?

  public init(taskID: TaskID, kind: ProjectKind?) {
    self.taskID = taskID
    self.kind = kind
  }
}

/// Files an open item in another open item of its context, at the end of that item's children, which makes it a
/// project; or with no parent makes the item top-level. Ignored for an item or a parent that is not open, a
/// parent in another context, a parent in the item's own subtree, and an item already there.
public struct TaskMoved: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The item it is filed in from now on; `nil` makes it top-level.
  public let parentID: TaskID?

  public init(taskID: TaskID, parentID: TaskID?) {
    self.taskID = taskID
    self.parentID = parentID
  }
}

public struct ContextCreated: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let name: String

  public init(contextID: ContextID, name: String) {
    self.contextID = contextID
    self.name = name
  }
}

public struct ContextRenamed: Equatable, Codable, Sendable {
  public let contextID: ContextID
  public let name: String

  public init(contextID: ContextID, name: String) {
    self.contextID = contextID
    self.name = name
  }
}

/// Takes a context away with everything in it: its tasks, projects, tags, plan and settings. The events that
/// made them stay in the log, as every event does; replay leaves them out.
public struct ContextDeleted: Equatable, Codable, Sendable {
  public let contextID: ContextID

  public init(contextID: ContextID) {
    self.contextID = contextID
  }
}

/// Takes an item across to another context, out of its parent and into that context's inbox, together with the items
/// open in it.
public struct TaskMovedToContext: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let contextID: ContextID

  public init(taskID: TaskID, contextID: ContextID) {
    self.taskID = taskID
    self.contextID = contextID
  }
}

/// How much a task matters. Importance only: never order, deadline or day.
public enum Priority: String, Codable, Sendable, CaseIterable {
  public init(from decoder: any Decoder) throws { self = try Self.decodeKnown(from: decoder) }

  /// A: must be addressed today.
  case critical = "A"
  /// B: meaningfully advances what matters.
  case important = "B"
  /// C: do when capacity remains.
  case optional = "C"
  /// Not committed to; kept for one day.
  case someday
}

/// Gives an open task a priority, or with none clears it.
public struct TaskPrioritized: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// The priority from now on; `nil` clears it.
  public let priority: Priority?

  public init(taskID: TaskID, priority: Priority?) {
    self.taskID = taskID
    self.priority = priority
  }
}

/// Gives an open task an estimate in minutes, or with none clears it.
public struct TaskEstimated: Equatable, Codable, Sendable {
  public let taskID: TaskID
  /// Minutes the task is expected to take; `nil` clears it.
  public let minutes: Int?

  public init(taskID: TaskID, minutes: Int?) {
    self.taskID = taskID
    self.minutes = minutes
  }
}

/// Changes one setting: global with no `contextID`, or an override for one context's `contextID`. `value` of
/// `nil` clears it, falling back to the global value (or, globally, to the built-in default).
public struct SettingChanged: Equatable, Codable, Sendable {
  /// The setting's raw key, as written to the log. A key `LibraryState.apply(_:)` does not recognise is
  /// ignored rather than failing the line, so an old build survives a log a newer one wrote.
  public let key: String
  public let value: String?
  public let contextID: ContextID?

  public init(key: SettingKey, value: String?, contextID: ContextID? = nil) {
    self.key = key.rawValue
    self.value = value
    self.contextID = contextID
  }
}

extension EventEnvelope {
  /// Total order for replay: Lamport counter, then device ID, then event ID.
  public static func replayOrder(_ lhs: EventEnvelope, _ rhs: EventEnvelope) -> Bool {
    (lhs.lamport, lhs.deviceID, lhs.id) < (rhs.lamport, rhs.deviceID, rhs.id)
  }
}
