/// A tag as the lists show it.
public struct TagItem: Equatable, Sendable, Identifiable, Codable {
  public let id: TagID
  public let name: String
  /// The one context the tag belongs to.
  public let contextID: ContextID

  public init(id: TagID, name: String, contextID: ContextID) {
    self.id = id
    self.name = name
    self.contextID = contextID
  }
}

extension LibraryState {
  /// Applies the events that create a tag and put it on a task or take it off.
  mutating func applyTagEvent(_ payload: EventPayload) {
    switch payload {
    case .tagCreated(let created):
      create(created)
    case .taskTagged(let tagged):
      tag(tagged)
    case .taskUntagged(let untagged):
      untag(untagged)
    case .tagDeleted(let deleted):
      delete(deleted.tagID)
    default:
      break
    }
  }

  /// Ignores a tag that already exists and a context that does not.
  private mutating func create(_ created: TagCreated) {
    guard hasContext(created.contextID) else { return ignore(.contextMissing) }
    guard !tagItems.contains(where: { $0.id == created.tagID }) else { return ignore(.alreadyExists) }
    tagItems.append(TagItem(id: created.tagID, name: created.name, contextID: created.contextID))
  }

  /// Ignores a dropped item, a tag that does not exist, and a tag of another context than the item's.
  private mutating func tag(_ tagged: TaskTagged) {
    guard requireExisting(tagged.taskID), let task = existingItem(tagged.taskID) else { return }
    guard let tag = tagItems.first(where: { $0.id == tagged.tagID }), tag.contextID == task.contextID else {
      return ignore(.tagMissing)
    }
    taskTags[tagged.taskID, default: []].insert(tagged.tagID)
  }

  /// Takes the tag out of the context's tags and off every task, open or completed.
  private mutating func delete(_ tagID: TagID) {
    guard tagItems.contains(where: { $0.id == tagID }) else { return }
    tagItems.removeAll { $0.id == tagID }
    for (taskID, carried) in taskTags where carried.contains(tagID) {
      let left = carried.subtracting([tagID])
      taskTags[taskID] = left.isEmpty ? nil : left
    }
  }

  /// How many tasks carry the tag, open or completed.
  public func tagUseCount(of tagID: TagID) -> Int {
    taskTags.values.filter { $0.contains(tagID) }.count
  }

  private mutating func untag(_ untagged: TaskUntagged) {
    guard var carried = taskTags[untagged.taskID] else { return }
    carried.remove(untagged.tagID)
    taskTags[untagged.taskID] = carried.isEmpty ? nil : carried
  }

  /// The tags of a context, in the order they were created.
  public func tags(in contextID: ContextID) -> [TagItem] {
    tagItems.filter { $0.contextID == contextID }
  }

  /// The tags a task carries, in the order they were created.
  public func tags(of taskID: TaskID) -> [TagItem] {
    guard let carried = taskTags[taskID] else { return [] }
    return tagItems.filter { carried.contains($0.id) }
  }

  /// How many open tasks each tag of the context carries; a tag no open task carries counts zero.
  public func taskCounts(ofTagsIn contextID: ContextID) -> [TagID: Int] {
    var counts = Dictionary(uniqueKeysWithValues: tags(in: contextID).map { ($0.id, 0) })
    for task in context(contextID).openTasks {
      for tagID in taskTags[task.id] ?? [] { counts[tagID, default: 0] += 1 }
    }
    return counts
  }

  /// The tag of this context with this name, ignoring case.
  public func tag(named name: String, in contextID: ContextID) -> TagItem? {
    tags(in: contextID).first { $0.name.lowercased() == name.lowercased() }
  }

  /// The open tasks that carry the tag, in capture order; none for a tag that does not exist.
  public func tasks(tagged tagID: TagID) -> [TaskItem] {
    guard let tag = tagItems.first(where: { $0.id == tagID }) else { return [] }
    return context(tag.contextID).openTasks.filter { taskTags[$0.id]?.contains(tagID) ?? false }
  }
}

/// How soon a due date falls, counted from today.
public enum DueRange: Sendable, CaseIterable {
  case overdue, today, nextSevenDays, later, noDate
}

/// What a list of tasks is narrowed to. A task has to pass every part that is set; within the tags, the
/// priorities and the due ranges, any one is enough.
public struct TaskFilter: Equatable, Sendable {
  /// Text the title or the notes have to contain, whatever the case; blank text is no filter.
  public var text: String
  /// Tags the task has to carry at least one of.
  public var tags: Set<TagID>
  /// The priorities the task has to have one of, `nil` being no priority.
  public var priorities: Set<Priority?>
  /// The project the task has to be filed in, or in one of its sub-projects.
  public var projectID: TaskID?
  /// The day the task has to be due on or before, of either kind of due date.
  public var dueBy: CalendarDate?
  /// The ranges the task's due date has to fall in one of.
  public var due: Set<DueRange>
  /// The day the task has to be planned for.
  public var plannedOn: CalendarDate?
  /// The modes the task has to be in one of. A project has no mode, so it never passes this on its own.
  public var modes: Set<TaskMode>

  public init(
    text: String = "", tags: Set<TagID> = [], priorities: Set<Priority?> = [], projectID: TaskID? = nil,
    dueBy: CalendarDate? = nil, due: Set<DueRange> = [], plannedOn: CalendarDate? = nil, modes: Set<TaskMode> = []
  ) {
    self.text = text
    self.tags = tags
    self.priorities = priorities
    self.projectID = projectID
    self.dueBy = dueBy
    self.due = due
    self.plannedOn = plannedOn
    self.modes = modes
  }

  /// Whether nothing is set, so every task passes.
  public var isEmpty: Bool {
    var blank = self
    blank.text = searchText
    return blank == TaskFilter()
  }

  /// The start of an ID, lowercased, when the text is written `id:` and the start of an ID; `nil` for any other text.
  /// Only text marked so is read as an ID, so an ordinary search is not polluted by IDs.
  public var idPrefix: String? {
    let trimmed = searchText
    guard trimmed.count > 3, trimmed.prefix(3).lowercased() == "id:" else { return nil }
    var rest = trimmed.dropFirst(3)
    while rest.first?.isWhitespace == true { rest.removeFirst() }
    return rest.isEmpty ? nil : rest.lowercased()
  }

  /// The text without the spaces around it.
  var searchText: String {
    var trimmed = Substring(text)
    while trimmed.first?.isWhitespace == true { trimmed.removeFirst() }
    while trimmed.last?.isWhitespace == true { trimmed.removeLast() }
    return String(trimmed)
  }
}

extension LibraryState {
  /// The open tasks of the context that pass the filter, in capture order.
  public func tasks(in contextID: ContextID, matching filter: TaskFilter, today: CalendarDate) -> [TaskItem] {
    let inProject = filter.projectID.map(subtree(of:))
    return context(contextID).openTasks.filter { matches($0, filter, today: today, inProject: inProject) }
  }

  /// Whether the task passes the filter. `inProject` is the projects the filter's project stands for.
  func matches(_ task: TaskItem, _ filter: TaskFilter, today: CalendarDate, inProject: Set<TaskID>?) -> Bool {
    guard filter.tags.isEmpty || !filter.tags.isDisjoint(with: taskTags[task.id] ?? []) else { return false }
    if !filter.priorities.isEmpty, !filter.priorities.contains(task.priority) { return false }
    if let inProject, !(task.parentID.map(inProject.contains) ?? false) { return false }
    if let dueBy = filter.dueBy, !(dueDates[task.id].map { $0.date <= dueBy } ?? false) { return false }
    if !filter.due.isEmpty, !filter.due.contains(dueRange(of: task.id, today: today)) { return false }
    if let plannedOn = filter.plannedOn, scheduledDates[task.id] != plannedOn { return false }
    if !filter.modes.isEmpty, task.kind != nil || !filter.modes.contains(mode(of: task.id)) { return false }
    if let prefix = filter.idPrefix { return task.id.rawValue.lowercased().hasPrefix(prefix) }
    let text = filter.searchText.lowercased()
    if !text.isEmpty, !(task.title.lowercased().contains(text) || (task.notes?.lowercased().contains(text) ?? false)) {
      return false
    }
    return true
  }

  /// How soon the task's own due date falls, the next seven days being the seven after today.
  private func dueRange(of id: TaskID, today: CalendarDate) -> DueRange {
    guard let due = dueDates[id]?.date else { return .noDate }
    if due < today { return .overdue }
    if due == today { return .today }
    return due <= today.adding(days: 7) ? .nextSevenDays : .later
  }
}

extension LibraryState {
  /// Whether an item is listed under the filter: it passes on its own, or, for a project, something open in it does.
  public func isShown(_ id: TaskID, matching filter: TaskFilter, today: CalendarDate) -> Bool {
    guard !filter.isEmpty else { return true }
    let inProject = filter.projectID.map(subtree(of:))
    return ([id] + descendants(of: id)).contains { candidate in
      items[candidate].map { matches($0.item, filter, today: today, inProject: inProject) } ?? false
    }
  }
}

extension LibraryState {
  /// The open tasks and projects of the context that pass the filter on their own, in capture order. A project
  /// that only holds a match is not among them.
  public func matchingItems(in contextID: ContextID, matching filter: TaskFilter, today: CalendarDate) -> [TaskItem] {
    let inProject = filter.projectID.map(subtree(of:))
    return order.compactMap { id in
      guard let stored = items[id], stored.status == .open, stored.item.contextID == contextID else { return nil }
      return matches(stored.item, filter, today: today, inProject: inProject) ? stored.item : nil
    }
  }
}
