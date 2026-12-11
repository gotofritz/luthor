// Duplicating a task and deleting an item for good. In their own file (SwiftLint file_length) rather than
// suppressed.
extension LibraryState {
  /// Applies the events that duplicate or delete; any other event changes nothing.
  mutating func applyStructure(_ payload: EventPayload) {
    switch payload {
    case .taskDuplicated(let duplicated):
      duplicate(duplicated)
    case .taskSplitOff(let split):
      // A link that would close a loop is ignored: the steps are a tree.
      guard split.taskID != split.origin, hasTask(split.taskID), hasTask(split.origin),
        !splitChain(from: split.origin).contains(split.taskID)
      else { return ignore(.invalidPlacement) }
      splitOrigins[split.taskID] = split.origin
    case .taskDeleted(let deleted):
      delete(deleted.taskID)
    case .childrenOrdered(let ordered):
      order(ordered)
    default:
      break
    }
  }

  /// Puts the items named first among the project's children, in the order given; the others follow in the
  /// order they had.
  private mutating func order(_ ordered: ChildrenOrdered) {
    guard requireOpen(ordered.parentID), let children = filed[ordered.parentID] else { return }
    var seen = Set<TaskID>()
    let named = ordered.taskIDs.filter { children.contains($0) && seen.insert($0).inserted }
    filed[ordered.parentID] = named + children.filter { !seen.contains($0) }
  }

  /// Makes the open item `copyID` out of the item `sourceID`, which is open or completed: in its parent if that
  /// is open and in its context, else loose, with its title, notes, priority, estimate, tags and rule, and a copy
  /// of everything filed in it that was not given up (see `copySubtree`). Returns whether it did; it does not
  /// for a `copyID` that exists already, so two devices making the same copy make one, nor for a `sourceID`
  /// that does not exist or was given up.
  mutating func copyTask(
    _ sourceID: TaskID,
    as copyID: TaskID,
    createdOn: CalendarDate?,
    keepingDueDates: Bool
  ) -> Bool {
    guard captureOrder[copyID] == nil, let source = existingItem(sourceID) else { return false }
    makeCopy(of: source, as: copyID, createdOn: createdOn, keepingDueDates: keepingDueDates)
    if let parentID = source.parentID, isOpen(parentID, in: source.contextID) { file(copyID, under: parentID) }
    copySubtree(of: sourceID, to: copyID, createdOn: createdOn, keepingDueDates: keepingDueDates)
    return true
  }

  /// The copy's entries: copies of the source's with IDs worked out from the copy. A copy of a repeat starts afresh,
  /// so its steps are unticked and no entry keeps a day, start or minutes.
  private func copiedEntries(of source: TaskItem, as copyID: TaskID, afresh: Bool) -> [TaskEntry] {
    source.entries.map { entry in
      TaskEntry(
        id: EntryID.copied(entry.id, under: copyID), text: entry.text,
        isDone: afresh ? entry.isDone.map { _ in false } : entry.isDone, date: afresh ? nil : entry.date,
        start: afresh ? nil : entry.start, minutes: afresh ? nil : entry.minutes)
    }
  }

  private mutating func makeCopy(
    of source: TaskItem, as copyID: TaskID, createdOn: CalendarDate?, keepingDueDates: Bool
  ) {
    captureOrder[copyID] = captureOrder.count
    order.append(copyID)
    items[copyID] = StoredItem(
      item: TaskItem(
        id: copyID, title: source.title, contextID: source.contextID, priority: source.priority,
        estimate: source.estimate, notes: source.notes, createdOn: createdOn, kind: source.kind, mode: source.mode,
        entries: copiedEntries(of: source, as: copyID, afresh: !keepingDueDates)),
      status: .open)
    taskTags[copyID] = taskTags[source.id]
    repeatRules[copyID] = repeatRules[source.id]
    if adHocTasks.contains(source.id) { adHocTasks.insert(copyID) }
  }

  /// Makes an open copy of every item that has `sourceID` as its parent and was not given up, completed or not,
  /// filed in `copyID`, and of what is filed in them, with IDs worked out from `copyID`. A copy of a repeat
  /// starts afresh, so its tasks keep their due dates only when `keepingDueDates`.
  private mutating func copySubtree(
    of sourceID: TaskID, to copyID: TaskID, createdOn: CalendarDate?, keepingDueDates: Bool
  ) {
    let children = order.filter { id in
      guard let stored = items[id], stored.item.parentID == sourceID else { return false }
      if case .dropped = stored.status { return false }
      return true
    }.enumerated().sorted { lhs, rhs in
      // The children filed now go in their order; the finished ones, in capture order, after them.
      let filedHere = filed[sourceID] ?? []
      let left = filedHere.firstIndex(of: lhs.element) ?? Int.max
      let right = filedHere.firstIndex(of: rhs.element) ?? Int.max
      return left != right ? left < right : lhs.offset < rhs.offset
    }.map(\.element)
    for childID in children {
      guard let child = items[childID]?.item else { continue }
      let childCopy = TaskID.copied(childID, under: copyID)
      guard captureOrder[childCopy] == nil else { continue }
      makeCopy(of: child, as: childCopy, createdOn: createdOn, keepingDueDates: keepingDueDates)
      file(childCopy, under: copyID)
      if keepingDueDates {
        dueDates[childCopy] = dueDates[childID]
        deferDates[childCopy] = deferDates[childID]
      }
      copySubtree(of: childID, to: childCopy, createdOn: createdOn, keepingDueDates: keepingDueDates)
    }
  }

  /// Whether the project exists: open, completed or dropped, but not deleted.
  func hasProject(_ projectID: TaskID) -> Bool {
    items[projectID]?.item.kind != nil
  }

  /// Copies the task, and its due date with it.
  private mutating func duplicate(_ duplicated: TaskDuplicated) {
    guard copyTask(duplicated.source, as: duplicated.copy, createdOn: duplicated.createdOn, keepingDueDates: true)
    else { return ignore(.alreadyExists) }
    dueDates[duplicated.copy] = dueDates[duplicated.source]
    deferDates[duplicated.copy] = deferDates[duplicated.source]
  }

  /// Takes an item, open, completed or dropped, out of every list with every item filed in it at any depth, and
  /// forgets what was set on them. Their place in the capture order stays, so capturing one again or reopening
  /// it brings nothing back. Ignores an item that does not exist.
  private mutating func delete(_ taskID: TaskID) {
    let doomed = family(of: taskID)
    guard !doomed.isEmpty else { return ignore(.itemMissing) }
    unfile(taskID)
    remove(doomed)
  }

  /// Forgets the items and everything set on them. They are no more in any list.
  mutating func remove(_ doomed: Set<TaskID>) {
    order.removeAll { doomed.contains($0) }
    forgetBlocks(of: doomed)
    finishedOrder.removeAll { doomed.contains($0) }
    for id in doomed {
      completedDays.removeValue(forKey: id)
      items.removeValue(forKey: id)
      filed.removeValue(forKey: id)
      forgetPlanning(of: id)
      dueDates.removeValue(forKey: id)
      deferDates.removeValue(forKey: id)
      repeatRules.removeValue(forKey: id)
      splitOrigins.removeValue(forKey: id)
      adHocTasks.remove(id)
      eventMatches = eventMatches.filter { $0.value != id }
      taskTags.removeValue(forKey: id)
      reviewRecords.plannedDays.removeValue(forKey: id)
      projectReviews.intervals.removeValue(forKey: id)
      projectReviews.reviewedOn.removeValue(forKey: id)
      projectReviews.chosenNext.removeValue(forKey: id)
    }
    reviewRecords.removeMinutes(ofTasks: doomed)
  }

  /// The item and every item that has it as an ancestor, in any state; empty for an item that does not exist.
  private func family(of taskID: TaskID) -> Set<TaskID> {
    guard items[taskID] != nil else { return [] }
    var found: Set<TaskID> = [taskID]
    var grew = true
    while grew {
      let size = found.count
      for stored in items.values {
        if let parentID = stored.item.parentID, found.contains(parentID) { found.insert(stored.item.id) }
      }
      grew = found.count > size
    }
    return found
  }
}
