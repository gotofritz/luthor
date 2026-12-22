extension Commands {
  /// The events that add what an export holds and the library does not have yet. An item, context or tag that
  /// exists is left as it is, so importing a file twice changes nothing, and a file from another Mac merges.
  /// Items are captured, given their fields while open, and only then completed or dropped, so a project
  /// that took its items along when it was finished does so again. The events count on from the Lamport counter
  /// of `log`, or from `lamport` if that is higher, so they outrank any older events that turn up later.
  public func importLibrary(
    _ export: LibraryExport, log: [EventEnvelope], startingAfter lamport: UInt64 = 0
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    var writer = ImportWriter(commands: self, after: max(lamport, lastLamport(of: log)))
    writer.addContexts(of: export, to: state, renaming: log.isEmpty)
    let knownTags = Set(state.tagItems.map(\.id))
    for tag in export.tags where !knownTags.contains(tag.id) {
      writer.add(.tagCreated(TagCreated(tagID: tag.id, name: tag.name, contextID: tag.context)))
    }
    writer.addSettings(of: export, to: state)
    if let days = export.reviewDefault, state.defaultReviewInterval == .weekly {
      writer.add(.reviewDefaultSet(ReviewDefaultSet(interval: ReviewInterval(days: days))))
    }
    let known = export.items.filter { state.items[$0.id] == nil }
    let contextIDs = Set(state.contexts.map(\.id) + export.contexts.map(\.id))
    if let missing = known.first(where: { !contextIDs.contains($0.context) }) { throw .noContext(missing.context) }
    for item in known { writer.addFields(of: item) }
    // Filing an item under a parent makes the parent a project, but a task that was a project once and had all
    // its tasks finished (so it could be turned back into one) still has them as children: it stays a task.
    let parents = Set(known.compactMap(\.parent))
    for item in known where item.kind == nil && parents.contains(item.id) {
      writer.add(.taskKindChanged(TaskKindChanged(taskID: item.id, kind: nil)))
    }
    // Children before their parent: a project finished first would take along an item that was finished
    // on its own.
    for item in known.reversed() where item.status != .open && item.finishedWith == nil {
      let id = item.id
      writer.add(
        item.status == .completed
          ? .taskCompleted(TaskCompleted(taskID: id)) : .taskDropped(TaskDropped(taskID: id)))
    }
    for item in known where item.status == .completed { writer.addEntriesOfCompleted(item) }
    return writer.events
  }
}

/// Collects the events of an import with ids and Lamport counters that continue the log.
private struct ImportWriter {
  let commands: Commands
  var next: UInt64
  private(set) var events: [EventEnvelope] = []

  init(commands: Commands, after lamport: UInt64) {
    self.commands = commands
    next = lamport + 1
  }

  mutating func add(_ payload: EventPayload) {
    events.append(
      EventEnvelope(
        id: EventID(commands.ids.next()), deviceID: commands.deviceID, lamport: next, payload: payload,
        writtenAt: commands.clock?.now()))
    next += 1
  }

  /// Creates the contexts the library lacks. With `renaming`, a context it has under another name takes the
  /// export's: an empty library has only the default context, which the export may have renamed.
  mutating func addContexts(of export: LibraryExport, to state: LibraryState, renaming: Bool) {
    for context in export.contexts {
      if let known = state.contexts.first(where: { $0.id == context.id }) {
        if renaming && known.name != context.name {
          add(.contextRenamed(ContextRenamed(contextID: context.id, name: context.name)))
        }
      } else {
        add(.contextCreated(ContextCreated(contextID: context.id, name: context.name)))
      }
    }
  }

  /// Gives the settings the library has no value for.
  mutating func addSettings(of export: LibraryExport, to state: LibraryState) {
    for setting in export.settings ?? [] {
      guard let key = SettingKey(rawValue: setting.key) else { continue }
      let existing: String? =
        if let context = setting.context { state.contextSettingOverrides[context]?[key] } else {
          state.globalSettingValues[key]
        }
      if existing == nil {
        add(.settingChanged(SettingChanged(key: key, value: setting.value, contextID: setting.context)))
      }
    }
  }

  /// A task planned with another estimate than it has now is estimated as it was planned, and estimated again after
  /// it is planned (see `addFields`). Returns the estimate it was planned with, if that differs.
  private mutating func addEstimate(of item: ExportedItem) -> Int? {
    let plannedWith = item.plannedEstimate
    if let planned = plannedWith {
      add(.taskEstimated(TaskEstimated(taskID: item.id, minutes: planned > 0 ? planned : nil)))
    } else if let minutes = item.estimate {
      add(.taskEstimated(TaskEstimated(taskID: item.id, minutes: minutes)))
    }
    return plannedWith
  }

  /// Captures the item and sets what it has while it is still open.
  mutating func addFields(of item: ExportedItem) {
    let id = item.id
    add(
      .taskCaptured(
        TaskCaptured(
          taskID: id, title: item.title, contextID: item.context, createdOn: item.createdOn, parentID: item.parent,
          kind: item.kind)))
    if let notes = item.notes { add(.taskNoted(TaskNoted(taskID: id, notes: notes))) }
    if let priority = item.priority { add(.taskPrioritized(TaskPrioritized(taskID: id, priority: priority))) }
    let plannedWith = addEstimate(of: item)
    // A completed task is given its entries after it is completed: the entries it was given since do not make it
    // remember a planned day it never had.
    if item.status != .completed { addEntryFields(of: item) }
    for tag in item.tags ?? [] { add(.taskTagged(TaskTagged(taskID: id, tagID: tag))) }
    if let day = item.scheduled { add(.taskScheduled(TaskScheduled(taskID: id, date: day))) }
    if plannedWith != nil, item.status != .completed {
      add(.taskEstimated(TaskEstimated(taskID: id, minutes: item.estimate)))
    }
    if let due = item.due {
      add(.taskDueSet(TaskDueSet(taskID: id, date: due.date, isHard: due.hard, minute: due.minute)))
    }
    if let rule = item.repeatRule { add(.taskRepeatSet(TaskRepeatSet(taskID: id, rule: rule))) }
    addReviewFields(of: item)
    if let handed = item.delegated {
      add(
        .taskDelegated(
          TaskDelegated(taskID: id, to: handed.person, since: handed.since, followUpDate: handed.followUp)))
    }
  }

  /// A completed task has its entries and its estimate after it is completed, so that the entries it was given since
  /// do not make it remember a planned day it never had, and note the estimate it was planned with.
  mutating func addEntriesOfCompleted(_ item: ExportedItem) {
    addEntryFields(of: item)
    if item.plannedEstimate != nil { add(.taskEstimated(TaskEstimated(taskID: item.id, minutes: item.estimate))) }
  }

  /// Gives the item its entries, in order.
  mutating func addEntryFields(of item: ExportedItem) {
    let id = item.id
    for entry in item.entries ?? [] {
      add(
        .entrySet(
          EntrySet(
            entryID: entry.id, taskID: id, text: entry.text, isDone: entry.done, date: entry.date,
            start: entry.start, minutes: entry.minutes)))
    }
  }

  /// Sets the item's weekly review: interval, last review and chosen next review.
  mutating func addReviewFields(of item: ExportedItem) {
    let id = item.id
    if let days = item.reviewEvery {
      add(.reviewIntervalSet(ReviewIntervalSet(taskID: id, interval: ReviewInterval(days: days))))
    }
    if let day = item.reviewedOn { add(.taskReviewed(TaskReviewed(taskID: id, date: day))) }
    if let day = item.reviewNext { add(.reviewDateSet(ReviewDateSet(taskID: id, date: day))) }
  }
}
