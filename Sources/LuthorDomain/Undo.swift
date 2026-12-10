/// What it takes to undo a command and then redo it: the events the command wrote, and the events that take
/// them back. Both are appended as new events, so the log only grows and a replay in any order gives the same state.
public struct UndoStep: Equatable, Sendable {
  /// The events the command wrote, to write again on redo.
  public let forward: [EventPayload]
  /// The events that put back what the command changed, in the order to write them.
  public let backward: [EventPayload]

  public init(forward: [EventPayload], backward: [EventPayload]) {
    self.forward = forward
    self.backward = backward
  }

  /// Whether Redo can write the command again. A command that captured or duplicated an item cannot: the item
  /// was deleted by the undo, and a deleted item's ID is never made again.
  public var isRedoable: Bool {
    !forward.contains {
      switch $0 {
      case .taskCaptured, .taskDuplicated: true
      default: false
      }
    }
  }
}

extension LibraryState {
  /// The step that undoes `events`, written when the state was `self`; `nil` if any of them cannot be taken back
  /// (such as a task deleted, or a repeating task's next one). A task captured is taken back by deleting it, in which case the command is not
  /// undoable. Each inverse restores the value held before, so the undo does not depend on what the event was.
  /// Events that change nothing a user would see (a tag created for a tagging) are left out of both lists.
  public func undoStep(for events: [EventPayload]) -> UndoStep? {
    var working = self
    var forward: [EventPayload] = []
    var inverses: [[EventPayload]] = []
    for (position, event) in events.enumerated() {
      let inverse = working.inverse(of: event)
      // Only a later event reads what this one did, so a single event leaves the state as it is, uncopied.
      if position < events.count - 1 { working.apply(event) }
      switch inverse {
      case .irreversible: return nil
      case .neutral: continue
      case .events(let taken):
        forward.append(event)
        inverses.append(taken)
      }
    }
    guard !forward.isEmpty else { return nil }
    return UndoStep(forward: forward, backward: inverses.reversed().flatMap { $0 })
  }

  /// The events that take `event` back, from the state before it.
  private func inverse(of event: EventPayload) -> Inverse {
    switch event {
    case .tagCreated:
      return .neutral
    case .taskCompleted(let done):
      guard items[done.taskID]?.status.isOpen == true else { return .irreversible }
      return .events([.taskReopened(TaskReopened(taskID: done.taskID))] + restoredPlanning(of: done.taskID))
    case .taskDropped(let dropped):
      guard items[dropped.taskID]?.status.isOpen == true else { return .irreversible }
      let reopened = EventPayload.taskReopened(TaskReopened(taskID: dropped.taskID))
      // Dropping forgets the day a task was planned for and who it waited for; reopening does not bring them back.
      return .events([reopened] + restoredPlanning(of: dropped.taskID))
    case .taskReopened(let reopened):
      guard let stored = items[reopened.taskID] else { return .irreversible }
      switch stored.status {
      case .completed:
        let day = completedDays[reopened.taskID]
        return .events([.taskCompleted(TaskCompleted(taskID: reopened.taskID, completedOn: day))])
      case .dropped: return .events([.taskDropped(TaskDropped(taskID: reopened.taskID))])
      case .open: return .irreversible
      }
    case .taskRenamed(let renamed):
      guard let item = items[renamed.taskID]?.item else { return .irreversible }
      return .events([.taskRenamed(TaskRenamed(taskID: item.id, title: item.title))])
    case .taskPrioritized(let prioritized):
      guard let item = items[prioritized.taskID]?.item else { return .irreversible }
      return .events([.taskPrioritized(TaskPrioritized(taskID: item.id, priority: item.priority))])
    case .taskEstimated(let estimated):
      guard let item = items[estimated.taskID]?.item else { return .irreversible }
      return .events([.taskEstimated(TaskEstimated(taskID: item.id, minutes: item.estimate))])
    case .taskMoved(let moved):
      return movedInverse(moved.taskID)
    case .childrenOrdered(let ordered):
      guard isOpen(ordered.parentID) else { return .irreversible }
      return .events([
        .childrenOrdered(ChildrenOrdered(parentID: ordered.parentID, taskIDs: filed[ordered.parentID] ?? []))
      ])
    case .taskDueSet(let due):
      return dueInverse(due.taskID)
    case .tagDeleted(let deleted):
      return tagDeletedInverse(deleted.tagID)
    case .taskTagged(let tagged):
      let had = taskTags[tagged.taskID]?.contains(tagged.tagID) ?? false
      return .events(had ? [] : [.taskUntagged(TaskUntagged(taskID: tagged.taskID, tagID: tagged.tagID))])
    case .taskUntagged(let untagged):
      let had = taskTags[untagged.taskID]?.contains(untagged.tagID) ?? false
      return .events(had ? [.taskTagged(TaskTagged(taskID: untagged.taskID, tagID: untagged.tagID))] : [])
    default:
      return planningInverse(of: event)
    }
  }

  /// The task moved back to the parent it had, and set again in its place among that parent's children, since
  /// moving it back files it last.
  /// Puts the due date back as it was, the time of day with it.
  private func dueInverse(_ taskID: TaskID) -> Inverse {
    let before = dueDates[taskID]
    let restored = TaskDueSet(
      taskID: taskID, date: before?.date, isHard: before?.isHard ?? false, minute: before?.minute)
    return .events([.taskDueSet(restored)])
  }

  private func movedInverse(_ taskID: TaskID) -> Inverse {
    guard let item = items[taskID]?.item else { return .irreversible }
    var events = [EventPayload.taskMoved(TaskMoved(taskID: item.id, parentID: item.parentID))]
    if let parentID = item.parentID, isOpen(parentID), let siblings = filed[parentID], siblings.count > 1 {
      events.append(.childrenOrdered(ChildrenOrdered(parentID: parentID, taskIDs: siblings)))
    }
    return .events(events)
  }

  /// The tag made again and put back on the open tasks that carried it; none if a completed task carried it too,
  /// as a completed task cannot be tagged.
  private func tagDeletedInverse(_ tagID: TagID) -> Inverse {
    guard let tag = tagItems.first(where: { $0.id == tagID }) else { return .irreversible }
    let carriers = order.filter { taskTags[$0]?.contains(tagID) ?? false }
    guard carriers.allSatisfy(isOpen) else { return .irreversible }
    let created = EventPayload.tagCreated(TagCreated(tagID: tag.id, name: tag.name, contextID: tag.contextID))
    return .events([created] + carriers.map { .taskTagged(TaskTagged(taskID: $0, tagID: tagID)) })
  }

  /// The events that put a block back as it stands now, ticked or not.
  func blockRestore(_ placed: PlacedBlock) -> [EventPayload] {
    let block = placed.block
    let set = EventPayload.blockSet(
      BlockSet(
        blockID: block.id, contextID: placed.contextID, date: placed.date, start: block.start, end: block.end,
        taskID: block.taskID, title: block.taskID == nil ? block.title : nil, entryID: block.entryID))
    return block.isDone ? [set, .blockTicked(BlockTicked(blockID: block.id, isDone: true))] : [set]
  }

  private func blockSetInverse(_ blockID: BlockID) -> Inverse {
    guard let before = dayBlocks[blockID] else { return .events([.blockRemoved(BlockRemoved(blockID: blockID))]) }
    return .events(blockRestore(before))
  }

  private func blockRemovedInverse(_ blockID: BlockID) -> Inverse {
    guard let before = dayBlocks[blockID] else { return .neutral }
    return .events(blockRestore(before))
  }

  /// `inverse(of:)` for the events about the day and who has a task, its repeat and its notes.
  private func planningInverse(of event: EventPayload) -> Inverse {
    switch event {
    case .taskCaptured(let captured):
      return .events([.taskDeleted(TaskDeleted(taskID: captured.taskID))])
    case .taskKindChanged(let changed):
      guard isOpen(changed.taskID), let item = items[changed.taskID]?.item else { return .irreversible }
      return .events([.taskKindChanged(TaskKindChanged(taskID: item.id, kind: item.kind))])
    case .taskScheduled(let scheduled):
      return .events(daySet(of: scheduled.taskID))
    case .taskUnscheduled(let unscheduled):
      return .events(daySet(of: unscheduled.taskID))
    case .taskDelegated(let delegated):
      return .events(delegationSet(of: delegated.taskID) + daySet(of: delegated.taskID))
    case .taskReclaimed(let reclaimed):
      return .events(delegationSet(of: reclaimed.taskID))
    case .taskStartSet(let start):
      let before = taskStarts[start.taskID]
      return .events([
        .taskStartSet(
          TaskStartSet(taskID: start.taskID, date: before?.date ?? start.date, minute: before?.minute))
      ])
    case .dayBlockSet(let block):
      return blockSetInverse(block.blockID)
    case .blockSet(let block):
      return blockSetInverse(block.blockID)
    case .dayBlockRemoved(let removed):
      return blockRemovedInverse(removed.blockID)
    case .blockRemoved(let removed):
      return blockRemovedInverse(removed.blockID)
    case .blockTicked(let ticked):
      guard let before = dayBlocks[ticked.blockID] else { return .neutral }
      return .events([.blockTicked(BlockTicked(blockID: ticked.blockID, isDone: before.block.isDone))])
    case .taskSplitOff:
      // Undoing the split deletes the step, which takes the link with it.
      return .neutral
    case .taskSessionSet, .taskSessionRemoved:
      // Older logs hold these; they are no longer read, so there is nothing to take back.
      return .neutral
    case .taskNoted(let noted):
      guard let item = items[noted.taskID]?.item else { return .irreversible }
      return .events([.taskNoted(TaskNoted(taskID: item.id, notes: item.notes))])
    case .taskRepeatSet(let repeating):
      let restored = TaskRepeatSet(taskID: repeating.taskID, rule: repeatRules[repeating.taskID])
      return .events([.taskRepeatSet(restored)])
    case .taskAdHocSet(let flag):
      let restored = TaskAdHocSet(taskID: flag.taskID, isAdHoc: adHocTasks.contains(flag.taskID))
      return .events([.taskAdHocSet(restored)])
    default:
      return structureInverse(of: event)
    }
  }

  /// The events that put the task back on the day it is planned for now, at the time it starts at, or off its day.
  /// Planning it for another day or taking it off its day forgets the time, so it is set again.
  private func daySet(of taskID: TaskID) -> [EventPayload] {
    guard let day = scheduledDates[taskID] else { return [.taskUnscheduled(TaskUnscheduled(taskID: taskID))] }
    var events = [EventPayload.taskScheduled(TaskScheduled(taskID: taskID, date: day))]
    if let start = taskStarts[taskID], start.date == day {
      events.append(.taskStartSet(TaskStartSet(taskID: taskID, date: day, minute: start.minute)))
    }
    return events
  }

  /// What completing or dropping a task forgets and reopening it does not bring back: the day it was planned for,
  /// at the time it started at, or who it was waiting for.
  /// A project takes the items open in it along, so they come back with it in the same way.
  func restoredPlanning(of taskID: TaskID) -> [EventPayload] {
    ([taskID] + descendants(of: taskID)).flatMap { id -> [EventPayload] in
      var events = daySet(of: id).filter(isScheduling)
      if let held = delegations[id] {
        events.append(
          .taskDelegated(TaskDelegated(taskID: id, to: held.person, since: held.since, followUpDate: held.followUpDate))
        )
      }
      return events
    }
  }

  /// Whether the event plans a task, as opposed to taking it off its day.
  private func isScheduling(_ event: EventPayload) -> Bool {
    if case .taskUnscheduled = event { return false }
    return true
  }

  /// The event that puts the task back with whoever has it now, or takes it back if no one does.
  private func delegationSet(of taskID: TaskID) -> [EventPayload] {
    guard let held = delegations[taskID] else { return [.taskReclaimed(TaskReclaimed(taskID: taskID))] }
    return [
      .taskDelegated(
        TaskDelegated(taskID: taskID, to: held.person, since: held.since, followUpDate: held.followUpDate))
    ]
  }
}

/// How an event is taken back.
enum Inverse {
  /// No way: the event is not one a user can undo.
  case irreversible
  /// Nothing to take back, and nothing to write again.
  case neutral
  case events([EventPayload])
}
