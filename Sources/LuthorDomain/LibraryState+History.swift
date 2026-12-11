extension EventPayload {
  /// Whether the event records something a `LibraryExport` cannot hold: the plan of a day (its order,
  /// start times and blocks), the daily review (time logged, reviewed days) and the
  /// tips with the day each was shown.
  /// A compaction carries these events over instead of dropping them.
  /// The switch names every case, with no default, so a new event type does not build until it is decided.
  public var isBeyondExport: Bool {
    switch self {
    case .completionDated, .dayPlanOrdered, .dayCapacitySet, .dayHoursSet, .taskStartSet, .dayBlockSet,
      .dayBlockRemoved, .blockSet, .blockRemoved, .blockTicked, .taskSplitOff, .taskTimeLogged, .unplannedTimeLogged,
      .dayReviewed, .tipSet,
      .tipRemoved, .tipShown, .tipsRewound, .calendarEventImported, .calendarEventRemoved, .calendarEventMatched,
      .calendarEventUnmatched:
      true
    case .taskCaptured, .taskCompleted, .taskReopened, .taskRenamed, .taskNoted, .taskKindChanged,
      .taskMoved, .contextCreated, .contextRenamed, .contextDeleted, .taskMovedToContext, .taskPrioritized,
      .taskEstimated, .settingChanged, .taskScheduled, .taskUnscheduled, .taskSessionSet,
      .taskSessionRemoved, .taskDelegated, .taskReclaimed, .taskDropped, .taskDueSet, .taskDeferUntilSet,
      .tagCreated,
      .taskTagged, .taskUntagged, .reviewDefaultSet, .reviewIntervalSet, .reviewDateSet, .taskReviewed,
      .reviewDatesRestored, .taskRepeatSet, .taskRecurred, .taskAdHocSet, .taskRecycled, .taskDuplicated,
      .taskDeleted, .childrenOrdered, .tagDeleted, .taskModeSet, .entrySet, .entryRemoved:
      false
    }
  }
}

extension EventPayload {
  /// The context a plan or review event is about; `nil` for any other event. A compaction drops these events when
  /// the context was deleted, as the rebuilt log no longer has it.
  public var plannedContext: ContextID? {
    switch self {
    case .dayPlanOrdered(let data): data.contextID
    case .dayCapacitySet(let data): data.contextID
    case .dayHoursSet(let data): data.contextID
    case .dayBlockSet(let data): data.contextID
    case .blockSet(let data): data.contextID
    case .calendarEventImported(let data): data.contextID
    case .unplannedTimeLogged(let data): data.contextID
    case .dayReviewed(let data): data.contextID
    default: nil
    }
  }
}

extension EventPayload {
  /// The tasks a plan or review event is about, empty for any other event. A compaction drops the event when one
  /// of them was deleted, as the rebuilt log no longer has it.
  public var plannedTasks: [TaskID] {
    switch self {
    case .completionDated(let data): [data.taskID]
    case .taskStartSet(let data): [data.taskID]
    case .blockSet(let data): data.taskID.map { [$0] } ?? []
    case .taskTimeLogged(let data): [data.taskID]
    case .taskSplitOff(let data): [data.taskID, data.origin]
    case .calendarEventMatched(let data): [data.taskID]
    default: []
    }
  }
}

extension LibraryState {
  /// What differs from `other` in the plan of the days and the daily review, in words, for a check that a
  /// rewritten log kept them; `nil` if both hold the same.
  public func firstDifferenceInPlanAndReview(from other: LibraryState) -> String? {
    if dayOrders != other.dayOrders { return "the plan's order differs" }
    if liveStarts != other.liveStarts { return "the start times differ" }
    if dayBlocks != other.dayBlocks { return "the blocks differ" }
    if importedEventStore != other.importedEventStore { return "the imported calendar events differ" }
    if eventMatches != other.eventMatches { return "the events matched to tasks differ" }
    if liveSplitOrigins != other.liveSplitOrigins { return "the steps split off differ" }
    if tips != other.tips { return "the tips differ" }
    let (mine, theirs) = (keptReviewRecords, other.keptReviewRecords)
    if mine != theirs { return "the time logged or reviewed days differ" + mine.differingParts(from: theirs) }
    return nil
  }

  /// The links of steps to the task they were split off from, without those whose task was deleted since: a
  /// rebuilt log has no task to point them at, and `splitOrigin(of:)` already reads them as none.
  private var liveSplitOrigins: [TaskID: TaskID] { splitOrigins.filter { hasTask($0.value) } }

  /// The review records a rebuilt log has to keep. An estimate a task was planned with is only history once the
  /// task has no day and was done on none: a rebuilt log has no way to remember that it was planned once, and a
  /// compaction may forget how the library came to be.
  private var keptReviewRecords: ReviewRecords {
    var kept = reviewRecords
    kept.plannedEstimates = kept.plannedEstimates.filter {
      scheduledDates[$0.key] != nil || kept.plannedDays[$0.key] != nil
    }
    return kept
  }
}
