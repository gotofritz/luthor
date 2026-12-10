import LuthorDomain

/// The keys of one line of the log.
enum EventLineKey: String, CodingKey {
  case type, id, device, lamport, data
  case writtenAt = "at"
}

/// One event type of the log format: the name written in `type`, the payload struct under `data`, and how to put
/// that struct back into an `EventPayload`.
struct EventTypeEntry: Sendable {
  let name: String
  let payloadType: ObjectIdentifier
  let decode: @Sendable (KeyedDecodingContainer<EventLineKey>) throws -> EventPayload

  init<Data: Codable & Sendable>(_ name: String, _ type: Data.Type, _ wrap: @escaping @Sendable (Data) -> EventPayload)
  {
    self.name = name
    payloadType = ObjectIdentifier(type)
    decode = { container in wrap(try container.decode(Data.self, forKey: .data)) }
  }
}

/// The single registration point for event types. Adding an event type is one row here (and its case in
/// `EventPayload` and `EventPayload.data`); the line codec reads and writes through this table and nowhere else.
///
/// The format is frozen: a name is only ever added to this table, never renamed or removed
/// (`Fixtures/frozen-event-types.txt` and `frozen-event-fields.txt` fail a test if one is).
enum EventTypeRegistry {
  static let entries: [EventTypeEntry] = [
    .init("TaskCaptured", TaskCaptured.self, EventPayload.taskCaptured),
    .init("TaskCompleted", TaskCompleted.self, EventPayload.taskCompleted),
    .init("TaskReopened", TaskReopened.self, EventPayload.taskReopened),
    .init("CompletionDated", CompletionDated.self, EventPayload.completionDated),
    .init("TaskRenamed", TaskRenamed.self, EventPayload.taskRenamed),
    .init("TaskNoted", TaskNoted.self, EventPayload.taskNoted),
    .init("TaskKindChanged", TaskKindChanged.self, EventPayload.taskKindChanged),
    .init("TaskMoved", TaskMoved.self, EventPayload.taskMoved),
    .init("ContextCreated", ContextCreated.self, EventPayload.contextCreated),
    .init("ContextRenamed", ContextRenamed.self, EventPayload.contextRenamed),
    .init("ContextDeleted", ContextDeleted.self, EventPayload.contextDeleted),
    .init("TaskMovedToContext", TaskMovedToContext.self, EventPayload.taskMovedToContext),
    .init("TaskPrioritized", TaskPrioritized.self, EventPayload.taskPrioritized),
    .init("TaskEstimated", TaskEstimated.self, EventPayload.taskEstimated),
    .init("SettingChanged", SettingChanged.self, EventPayload.settingChanged),
    .init("TaskScheduled", TaskScheduled.self, EventPayload.taskScheduled),
    .init("TaskUnscheduled", TaskUnscheduled.self, EventPayload.taskUnscheduled),
    .init("DayPlanOrdered", DayPlanOrdered.self, EventPayload.dayPlanOrdered),
    .init("DayCapacitySet", DayCapacitySet.self, EventPayload.dayCapacitySet),
    .init("DayHoursSet", DayHoursSet.self, EventPayload.dayHoursSet),
    .init("TaskStartSet", TaskStartSet.self, EventPayload.taskStartSet),
    .init("DayBlockSet", DayBlockSet.self, EventPayload.dayBlockSet),
    .init("DayBlockRemoved", DayBlockRemoved.self, EventPayload.dayBlockRemoved),
    .init("BlockSet", BlockSet.self, EventPayload.blockSet),
    .init("BlockRemoved", BlockRemoved.self, EventPayload.blockRemoved),
    .init("BlockTicked", BlockTicked.self, EventPayload.blockTicked),
    .init("TaskModeSet", TaskModeSet.self, EventPayload.taskModeSet),
    .init("EntrySet", EntrySet.self, EventPayload.entrySet),
    .init("EntryRemoved", EntryRemoved.self, EventPayload.entryRemoved),
    .init("TaskSessionSet", TaskSessionSet.self, EventPayload.taskSessionSet),
    .init("TaskSessionRemoved", TaskSessionRemoved.self, EventPayload.taskSessionRemoved),
    .init("TaskDelegated", TaskDelegated.self, EventPayload.taskDelegated),
    .init("TaskReclaimed", TaskReclaimed.self, EventPayload.taskReclaimed),
    .init("TaskDropped", TaskDropped.self, EventPayload.taskDropped),
    .init("TaskDueSet", TaskDueSet.self, EventPayload.taskDueSet),
    .init("TaskDeferUntilSet", TaskDeferUntilSet.self, EventPayload.taskDeferUntilSet),
    .init("TagCreated", TagCreated.self, EventPayload.tagCreated),
    .init("TaskTagged", TaskTagged.self, EventPayload.taskTagged),
    .init("TaskUntagged", TaskUntagged.self, EventPayload.taskUntagged),
    .init("TaskTimeLogged", TaskTimeLogged.self, EventPayload.taskTimeLogged),
    .init("UnplannedTimeLogged", UnplannedTimeLogged.self, EventPayload.unplannedTimeLogged),
    .init("DayReviewed", DayReviewed.self, EventPayload.dayReviewed),
    .init("ReviewDefaultSet", ReviewDefaultSet.self, EventPayload.reviewDefaultSet),
    .init("ReviewIntervalSet", ReviewIntervalSet.self, EventPayload.reviewIntervalSet),
    .init("ReviewDateSet", ReviewDateSet.self, EventPayload.reviewDateSet),
    .init("TaskReviewed", TaskReviewed.self, EventPayload.taskReviewed),
    .init("ReviewDatesRestored", ReviewDatesRestored.self, EventPayload.reviewDatesRestored),
    .init("TaskRepeatSet", TaskRepeatSet.self, EventPayload.taskRepeatSet),
    .init("TaskRecurred", TaskRecurred.self, EventPayload.taskRecurred),
    .init("TaskAdHocSet", TaskAdHocSet.self, EventPayload.taskAdHocSet),
    .init("TaskRecycled", TaskRecycled.self, EventPayload.taskRecycled),
    .init("TaskDuplicated", TaskDuplicated.self, EventPayload.taskDuplicated),
    .init("TaskSplitOff", TaskSplitOff.self, EventPayload.taskSplitOff),
    .init("TaskDeleted", TaskDeleted.self, EventPayload.taskDeleted),
    .init("ChildrenOrdered", ChildrenOrdered.self, EventPayload.childrenOrdered),
    .init("TagDeleted", TagDeleted.self, EventPayload.tagDeleted),
    .init("TipSet", TipSet.self, EventPayload.tipSet),
    .init("TipRemoved", TipRemoved.self, EventPayload.tipRemoved),
    .init("TipShown", TipShown.self, EventPayload.tipShown),
    .init("TipsRewound", TipsRewound.self, EventPayload.tipsRewound),
    .init("CalendarEventImported", CalendarEventImported.self, EventPayload.calendarEventImported),
    .init("CalendarEventRemoved", CalendarEventRemoved.self, EventPayload.calendarEventRemoved),
    .init("CalendarEventMatched", CalendarEventMatched.self, EventPayload.calendarEventMatched),
    .init("CalendarEventUnmatched", CalendarEventUnmatched.self, EventPayload.calendarEventUnmatched),
  ]

  private static let byName: [String: EventTypeEntry] = Dictionary(uniqueKeysWithValues: entries.map { ($0.name, $0) })
  private static let byPayloadType: [ObjectIdentifier: EventTypeEntry] = Dictionary(
    uniqueKeysWithValues: entries.map { ($0.payloadType, $0) })

  /// The entry written as `name`; `nil` for a type this build does not know.
  static func entry(named name: String) -> EventTypeEntry? { byName[name] }

  /// The entry of the payload's type; `nil` for a payload no row registers.
  static func entry(for payload: EventPayload) -> EventTypeEntry? {
    byPayloadType[ObjectIdentifier(type(of: payload.data))]
  }
}
