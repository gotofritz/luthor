/// The tasks and projects of a library as plain data, for a text copy that does not depend on the event log:
/// what exists and where it stands, not how it got there. History (time logged, reviewed days, the plan's
/// manual order and single-day capacities) is not part of it. Settings and the weekly project review are, as
/// they are state.
public struct LibraryExport: Equatable, Codable, Sendable {
  public static let formatVersion = 2

  public var format: Int
  public var contexts: [ExportedContext]
  public var tags: [ExportedTag]
  /// Every setting that was changed, global and per context; left out when there is none.
  public var settings: [ExportedSetting]?
  /// Days between project reviews unless a project has its own, 0 for off; left out for the weekly default.
  public var reviewDefault: Int?
  /// Parents come before their children, children in the order of their project; roots in capture order.
  public var items: [ExportedItem]

  public init(
    format: Int = LibraryExport.formatVersion, contexts: [ExportedContext], tags: [ExportedTag],
    settings: [ExportedSetting]? = nil, reviewDefault: Int? = nil, items: [ExportedItem]
  ) {
    self.format = format
    self.contexts = contexts
    self.tags = tags
    self.settings = settings
    self.reviewDefault = reviewDefault
    self.items = items
  }
}

extension LibraryExport {
  /// What differs from `other`, in words, for an error that has to say why two libraries are not the same;
  /// `nil` if they hold the same.
  public func firstDifference(from other: LibraryExport) -> String? {
    if contexts != other.contexts { return "the contexts differ" }
    if tags != other.tags { return "the tags differ" }
    if settings != other.settings { return "the settings differ" }
    if reviewDefault != other.reviewDefault { return "the default review interval differs" }
    if items.count != other.items.count { return "\(items.count) items became \(other.items.count)" }
    let differing = zip(items, other.items).filter { $0.0 != $0.1 }
    if let (before, after) = differing.first {
      var text = "item \(before.id.short) differs in \(before.differingFields(from: after).joined(separator: ", "))"
      let more = differing.count - 1
      if more > 0 { text += "; \(more) more item\(more == 1 ? "" : "s") differ\(more == 1 ? "s" : "")" }
      return text
    }
    return nil
  }
}

extension ExportedItem {
  /// The fields that differ from `other`, each with what it was and what it is now; "position" when they are not
  /// the same item. The fields that hold what the user wrote (title, notes, entries, who a task is delegated to)
  /// are named and their values left out: a message about a difference ends up in the diagnostics log, which never
  /// holds the text of a task.
  func differingFields(from other: ExportedItem) -> [String] {
    if id != other.id { return ["position"] }
    let written: Set<String> = ["title", "notes", "entries", "delegated"]
    var names: [String] = []
    for (mine, theirs) in zip(Mirror(reflecting: self).children, Mirror(reflecting: other).children) {
      guard let label = mine.label, String(describing: mine.value) != String(describing: theirs.value) else {
        continue
      }
      names.append(
        written.contains(label)
          ? label : "\(label) (was \(Self.plain(mine.value)), now \(Self.plain(theirs.value)))")
    }
    return names.isEmpty ? ["something else"] : names
  }

  /// A value as short text, `none` for an empty optional.
  private static func plain(_ value: Any) -> String {
    let mirror = Mirror(reflecting: value)
    guard mirror.displayStyle == .optional else { return String(describing: value) }
    return mirror.children.first.map { plain($0.value) } ?? "none"
  }
}

public struct ExportedContext: Equatable, Codable, Sendable {
  public var id: ContextID
  public var name: String

  public init(id: ContextID, name: String) {
    self.id = id
    self.name = name
  }
}

public struct ExportedSetting: Equatable, Codable, Sendable {
  public var key: String
  public var value: String
  /// The context it is set for; left out for a global setting.
  public var context: ContextID?

  public init(key: String, value: String, context: ContextID? = nil) {
    self.key = key
    self.value = value
    self.context = context
  }
}

public struct ExportedTag: Equatable, Codable, Sendable {
  public var id: TagID
  public var name: String
  public var context: ContextID

  public init(id: TagID, name: String, context: ContextID) {
    self.id = id
    self.name = name
    self.context = context
  }
}

/// An entry of a task's list. A field that is not set is left out of the text.
public struct ExportedEntry: Equatable, Codable, Sendable {
  public var id: EntryID
  public var text: String
  /// Whether it is ticked; left out for an entry with no tick box.
  public var done: Bool?
  public var date: CalendarDate?
  /// Minutes after midnight on its day.
  public var start: Int?
  public var minutes: Int?

  public init(
    id: EntryID, text: String, done: Bool? = nil, date: CalendarDate? = nil, start: Int? = nil, minutes: Int? = nil
  ) {
    self.id = id
    self.text = text
    self.done = done
    self.date = date
    self.start = start
    self.minutes = minutes
  }
}

/// A task or project. A field that is not set is left out of the text.
public struct ExportedItem: Equatable, Codable, Sendable {
  public enum Status: String, Codable, Sendable {
    case open, completed, dropped
  }

  public struct Due: Equatable, Codable, Sendable {
    public var date: CalendarDate
    public var hard: Bool
    /// The minute after midnight it is due at; left out when it has no time.
    public var minute: Int?

    public init(date: CalendarDate, hard: Bool, minute: Int? = nil) {
      self.date = date
      self.hard = hard
      self.minute = minute
    }
  }

  public struct Delegated: Equatable, Codable, Sendable {
    public var person: String
    public var since: CalendarDate
    public var followUp: CalendarDate?

    public init(person: String, since: CalendarDate, followUp: CalendarDate? = nil) {
      self.person = person
      self.since = since
      self.followUp = followUp
    }
  }

  public var id: TaskID
  public var title: String
  public var context: ContextID
  public var parent: TaskID?
  /// `parallel` or `sequential` for a project; left out for a task.
  public var kind: ProjectKind?
  public var notes: String?
  /// The task's list, in order; left out when it has none.
  public var entries: [ExportedEntry]?
  public var priority: Priority?
  public var estimate: Int?
  /// The estimate the task was first planned with, 0 for none, when it differs from `estimate`: the daily review
  /// measures the time spent against it. Left out when it is the same, or the task was never planned.
  public var plannedEstimate: Int?
  public var createdOn: CalendarDate?
  public var status: Status
  /// The project whose completion or drop took this item along.
  public var finishedWith: TaskID?
  public var scheduled: CalendarDate?
  public var due: Due?
  public var repeatRule: RepeatRule?
  public var delegated: Delegated?
  public var tags: [TagID]?
  /// Days between reviews of this project, 0 for off; left out when it has no interval of its own.
  public var reviewEvery: Int?
  public var reviewedOn: CalendarDate?
  /// The day chosen for the next review.
  public var reviewNext: CalendarDate?

  public init(
    id: TaskID, title: String, context: ContextID, parent: TaskID? = nil, kind: ProjectKind? = nil,
    notes: String? = nil, priority: Priority? = nil, estimate: Int? = nil, createdOn: CalendarDate? = nil,
    status: Status = .open, finishedWith: TaskID? = nil, scheduled: CalendarDate? = nil, due: Due? = nil,
    repeatRule: RepeatRule? = nil, delegated: Delegated? = nil,
    tags: [TagID]? = nil,
    reviewEvery: Int? = nil, reviewedOn: CalendarDate? = nil, reviewNext: CalendarDate? = nil,
    entries: [ExportedEntry]? = nil, plannedEstimate: Int? = nil
  ) {
    self.id = id
    self.title = title
    self.context = context
    self.parent = parent
    self.kind = kind
    self.notes = notes
    self.priority = priority
    self.estimate = estimate
    self.createdOn = createdOn
    self.status = status
    self.finishedWith = finishedWith
    self.scheduled = scheduled
    self.due = due
    self.repeatRule = repeatRule
    self.delegated = delegated
    self.tags = tags
    self.reviewEvery = reviewEvery
    self.reviewedOn = reviewedOn
    self.reviewNext = reviewNext
    self.entries = entries
    self.plannedEstimate = plannedEstimate
  }
}

extension LibraryState {
  /// Every context, tag and item, open, completed and dropped.
  public func export() -> LibraryExport {
    LibraryExport(
      contexts: contexts.map { ExportedContext(id: $0.id, name: $0.name) },
      tags: tagItems.map { ExportedTag(id: $0.id, name: $0.name, context: $0.contextID) },
      settings: exportedSettings(),
      reviewDefault: projectReviews.defaultInterval == .weekly ? nil : projectReviews.defaultInterval.days ?? 0,
      items: exportOrder().compactMap(exportedItem))
  }

  private func exportedSettings() -> [ExportedSetting]? {
    let global = globalSettingValues.map { ExportedSetting(key: $0.key.rawValue, value: $0.value) }
    let perContext = contextSettingOverrides.flatMap { context, values in
      values.map { ExportedSetting(key: $0.key.rawValue, value: $0.value, context: context) }
    }
    let all = (global + perContext).sorted {
      ($0.context?.rawValue ?? "", $0.key) < ($1.context?.rawValue ?? "", $1.key)
    }
    return all.isEmpty ? nil : all
  }

  /// Roots in capture order, each followed by its descendants: first the items filed in it, in their order,
  /// then those finished on their own. An item whose parent no longer exists comes last, as a root.
  private func exportOrder() -> [TaskID] {
    var result: [TaskID] = []
    var seen = Set<TaskID>()
    func visit(_ id: TaskID) {
      guard seen.insert(id).inserted else { return }
      result.append(id)
      let filedHere = (filed[id] ?? []).filter { linkedParent(of: $0) == id }
      let rest = order.filter { linkedParent(of: $0) == id && !filedHere.contains($0) }
      for child in filedHere + rest { visit(child) }
    }
    for id in order where linkedParent(of: id) == nil { visit(id) }
    for id in order { visit(id) }
    return result
  }

  /// The parent an item is exported under. A parent in another context is let go: the link could not be written
  /// again (an item is only filed in a parent of its own context), and reopening the item ignores it.
  private func linkedParent(of id: TaskID) -> TaskID? {
    guard let item = items[id]?.item, let parentID = item.parentID, items[parentID]?.item.contextID == item.contextID
    else {
      return nil
    }
    return parentID
  }

  private func exportedItem(_ id: TaskID) -> ExportedItem? {
    guard let stored = items[id] else { return nil }
    let item = stored.item
    var exported = ExportedItem(
      id: id, title: item.title, context: item.contextID, parent: linkedParent(of: id), kind: item.kind,
      notes: item.notes,
      priority: item.priority, estimate: item.estimate, createdOn: item.createdOn)
    switch stored.status {
    case .open: break
    case .completed(let with):
      exported.status = .completed
      exported.finishedWith = with
    case .dropped(let with):
      exported.status = .dropped
      exported.finishedWith = with
    }
    exported.entries =
      item.entries.isEmpty
      ? nil
      : item.entries.map {
        ExportedEntry(id: $0.id, text: $0.text, done: $0.isDone, date: $0.date, start: $0.start, minutes: $0.minutes)
      }
    // An open task is on the days of its entries (and blocks), which are exported with it. A completed task is on no day
    // any more, but remembers the one it was, which the review of that day lists it under: written back as its day,
    // and completing it again records it.
    exported.scheduled = isOpen(id) ? nil : reviewRecords.plannedDays[id]
    let hasPlannedEntry = item.entries.contains { $0.date != nil && $0.isDone != true }
    if exported.scheduled != nil || hasPlannedEntry || scheduledDate(of: id) != nil, hasTask(id),
      let planned = reviewRecords.plannedEstimates[id], planned.minutes != item.estimate
    {
      exported.plannedEstimate = planned.minutes ?? 0
      // A task planned by its blocks alone has no entry to note the estimate it was planned with when it is
      // rebuilt: its day says so, as an old log's plan event did.
      if exported.scheduled == nil, !hasPlannedEntry { exported.scheduled = scheduledDate(of: id) }
    }
    exported.due = dueDates[id].map { ExportedItem.Due(date: $0.date, hard: $0.isHard, minute: $0.minute) }
    exported.repeatRule = repeatRules[id]
    exported.delegated = delegations[id].map {
      ExportedItem.Delegated(person: $0.person, since: $0.since, followUp: $0.followUpDate)
    }
    exported.reviewEvery = projectReviews.intervals[id].map { $0.days ?? 0 }
    exported.reviewedOn = projectReviews.reviewedOn[id]
    exported.reviewNext = projectReviews.chosenNext[id]
    if let tagIDs = taskTags[id], !tagIDs.isEmpty {
      exported.tags = tagItems.map(\.id).filter { tagIDs.contains($0) }
    }
    return exported
  }
}
