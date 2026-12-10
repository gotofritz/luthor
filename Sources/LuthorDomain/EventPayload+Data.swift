extension EventPayload {
  /// What the event carries, whichever its type: the payload struct the log writes under `data`.
  public var data: any (Codable & Sendable) {
    switch self {
    case .taskCaptured(let data): data
    case .taskCompleted(let data): data
    case .taskReopened(let data): data
    case .completionDated(let data): data
    case .taskRenamed(let data): data
    case .taskNoted(let data): data
    case .taskKindChanged(let data): data
    case .taskMoved(let data): data
    case .contextCreated(let data): data
    case .contextRenamed(let data): data
    case .contextDeleted(let data): data
    case .taskMovedToContext(let data): data
    case .taskPrioritized(let data): data
    case .taskEstimated(let data): data
    case .settingChanged(let data): data
    case .taskScheduled(let data): data
    case .taskUnscheduled(let data): data
    case .dayPlanOrdered(let data): data
    case .dayCapacitySet(let data): data
    case .dayHoursSet(let data): data
    case .taskStartSet(let data): data
    case .dayBlockSet(let data): data
    case .dayBlockRemoved(let data): data
    case .blockSet(let data): data
    case .taskModeSet(let data): data
    case .entrySet(let data): data
    case .entryRemoved(let data): data
    case .blockRemoved(let data): data
    case .blockTicked(let data): data
    case .taskSessionSet(let data): data
    case .taskSessionRemoved(let data): data
    case .taskDelegated(let data): data
    case .taskReclaimed(let data): data
    case .taskDropped(let data): data
    case .taskDueSet(let data): data
    case .taskDeferUntilSet(let data): data
    case .tagCreated(let data): data
    case .taskTagged(let data): data
    case .taskUntagged(let data): data
    case .taskTimeLogged(let data): data
    case .unplannedTimeLogged(let data): data
    case .dayReviewed(let data): data
    case .reviewDefaultSet(let data): data
    case .reviewIntervalSet(let data): data
    case .reviewDateSet(let data): data
    case .taskReviewed(let data): data
    case .reviewDatesRestored(let data): data
    case .taskRepeatSet(let data): data
    case .taskRecurred(let data): data
    case .taskAdHocSet(let data): data
    case .taskRecycled(let data): data
    case .taskDuplicated(let data): data
    case .taskSplitOff(let data): data
    case .taskDeleted(let data): data
    case .childrenOrdered(let data): data
    case .tagDeleted(let data): data
    case .tipSet(let data): data
    case .tipRemoved(let data): data
    case .tipShown(let data): data
    case .tipsRewound(let data): data
    case .calendarEventImported(let data): data
    case .calendarEventRemoved(let data): data
    case .calendarEventMatched(let data): data
    case .calendarEventUnmatched(let data): data
    }
  }
}
