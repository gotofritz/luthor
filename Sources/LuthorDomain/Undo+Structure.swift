// The inverses of the events that order a day's plan, move an item to another context, change when a project is
// reviewed, hold a task back until a start date and duplicate an item. In their own file (SwiftLint file_length) rather than suppressed.
extension LibraryState {
  /// `inverse(of:)` for those events; any other event has no way to be taken back.
  func structureInverse(of event: EventPayload) -> Inverse {
    switch event {
    case .dayPlanOrdered(let ordered):
      // An order that was none is put back as an empty one, which plans the same.
      let before = manualOrder(in: ordered.contextID, on: ordered.date) ?? []
      return .events([
        .dayPlanOrdered(DayPlanOrdered(contextID: ordered.contextID, date: ordered.date, taskIDs: before))
      ])
    case .taskMovedToContext(let moved):
      return movedToContextInverse(moved)
    case .reviewIntervalSet(let set):
      guard isOpen(set.taskID) else { return .irreversible }
      return .events([
        .reviewIntervalSet(ReviewIntervalSet(taskID: set.taskID, interval: reviewOverride(of: set.taskID)))
      ])
    case .reviewDateSet(let set):
      return reviewDatesInverse(of: set.taskID)
    case .taskReviewed(let reviewed):
      return reviewDatesInverse(of: reviewed.taskID)
    case .taskDeferUntilSet(let held):
      return .events([.taskDeferUntilSet(TaskDeferUntilSet(taskID: held.taskID, date: deferDates[held.taskID]))])
    case .taskDuplicated(let duplicated):
      // A copy made earlier is not this one: deleting it would take the wrong item.
      guard captureOrder[duplicated.copy] == nil, existingItem(duplicated.source) != nil else {
        return .irreversible
      }
      return .events([.taskDeleted(TaskDeleted(taskID: duplicated.copy))])
    case .calendarEventMatched(let matched):
      return .events(
        matchPutBack(ImportedEventKey(calendarID: matched.calendarID, uid: matched.uid, occurrence: matched.occurrence))
      )
    case .calendarEventUnmatched(let unmatched):
      return .events(
        matchPutBack(
          ImportedEventKey(calendarID: unmatched.calendarID, uid: unmatched.uid, occurrence: unmatched.occurrence)))
    case .taskModeSet, .entrySet, .entryRemoved:
      return entryInverse(of: event)
    default:
      return .irreversible
    }
  }

  /// The events that put a task's mode or an entry of its list back as it is now.
  private func entryInverse(of event: EventPayload) -> Inverse {
    switch event {
    case .taskModeSet(let set):
      guard let item = items[set.taskID]?.item else { return .irreversible }
      return .events([.taskModeSet(TaskModeSet(taskID: item.id, mode: item.mode))])
    case .entrySet(let set):
      guard let item = items[set.taskID]?.item else { return .irreversible }
      guard let held = item.entries.first(where: { $0.id == set.entryID }) else {
        return .events([.entryRemoved(EntryRemoved(taskID: set.taskID, entryID: set.entryID))])
      }
      return .events([entrySet(of: held, in: set.taskID, at: nil)])
    case .entryRemoved(let removed):
      guard let item = items[removed.taskID]?.item,
        let position = item.entries.firstIndex(where: { $0.id == removed.entryID })
      else { return .neutral }
      return .events([entrySet(of: item.entries[position], in: removed.taskID, at: position)])
    default:
      return .irreversible
    }
  }

  private func entrySet(of entry: TaskEntry, in taskID: TaskID, at position: Int?) -> EventPayload {
    .entrySet(
      EntrySet(
        entryID: entry.id, taskID: taskID, text: entry.text, isDone: entry.isDone, date: entry.date,
        start: entry.start, minutes: entry.minutes, position: position))
  }

  /// The event that puts an imported event's match back as it is now: the task it is matched to, or none.
  private func matchPutBack(_ key: ImportedEventKey) -> [EventPayload] {
    guard let before = matchedTask(of: key) else {
      return [
        .calendarEventUnmatched(
          CalendarEventUnmatched(calendarID: key.calendarID, uid: key.uid, occurrence: key.occurrence))
      ]
    }
    return [
      .calendarEventMatched(
        CalendarEventMatched(calendarID: key.calendarID, uid: key.uid, occurrence: key.occurrence, taskID: before))
    ]
  }

  /// The two review days the project holds now, put back.
  private func reviewDatesInverse(of projectID: TaskID) -> Inverse {
    guard isOpen(projectID) else { return .irreversible }
    let restored = ReviewDatesRestored(
      taskID: projectID, lastReviewed: lastReviewDate(of: projectID), nextReview: chosenReviewDate(of: projectID))
    return .events([.reviewDatesRestored(restored)])
  }

  /// The item, and the items open in it, put back in the context they were in: filed again in the project it was
  /// in, in its place among that project's children, and planned, delegated and tagged as before, which moving
  /// to another context lets go.
  private func movedToContextInverse(_ moved: TaskMovedToContext) -> Inverse {
    guard isOpen(moved.taskID), let item = items[moved.taskID]?.item, hasContext(moved.contextID) else {
      return .irreversible
    }
    guard item.contextID != moved.contextID else { return .neutral }
    var events = [EventPayload.taskMovedToContext(TaskMovedToContext(taskID: item.id, contextID: item.contextID))]
    if let parentID = item.parentID {
      guard isOpen(parentID) else { return .irreversible }
      events.append(.taskMoved(TaskMoved(taskID: item.id, parentID: parentID)))
      if let siblings = filed[parentID], siblings.count > 1 {
        events.append(.childrenOrdered(ChildrenOrdered(parentID: parentID, taskIDs: siblings)))
      }
    }
    events += restoredPlanning(of: item.id)
    let moved = Set([item.id] + descendants(of: item.id))
    events += dayBlocks.values.filter { $0.block.taskID.map(moved.contains) ?? false }
      .sorted { $0.block.id.rawValue < $1.block.id.rawValue }.flatMap(blockRestore)
    for id in [item.id] + descendants(of: item.id) {
      events += order(of: taskTags[id]).map { .taskTagged(TaskTagged(taskID: id, tagID: $0)) }
    }
    return .events(events)
  }

  /// The tags in the order they were made, so what is written does not depend on how a set is ordered.
  private func order(of tags: Set<TagID>?) -> [TagID] {
    tagItems.map(\.id).filter { tags?.contains($0) ?? false }
  }
}
