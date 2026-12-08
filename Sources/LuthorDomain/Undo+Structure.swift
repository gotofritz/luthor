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
    default:
      return .irreversible
    }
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
