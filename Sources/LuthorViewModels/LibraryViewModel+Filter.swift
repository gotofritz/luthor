import LuthorDomain

// The filter over the lists on screen, set from the bar next to the search box. In its own file (SwiftLint
// file_length) rather than suppressed.
extension LibraryViewModel {
  /// Whether anything narrows the lists; blank search text does not.
  public var isFiltering: Bool { !filter.isEmpty }

  /// Whether the filter holds a part the search box does not show (tags, priorities, dates, modes), which the chips list.
  public var hasFilterChips: Bool {
    var chipped = filter
    chipped.text = ""
    return !chipped.isEmpty
  }

  /// Whether the view shown lists tasks, so a filter can narrow it.
  public var canFilter: Bool {
    switch section {
    case .inbox, .projects, .priorities, .today, .calendar, .tags: true
    case .review, .weeklyReview, .settings: false
    }
  }

  /// Drops the whole filter.
  public func clearFilter() {
    filter = TaskFilter()
  }

  /// Narrows the lists to the tasks that carry the tag too (any of the tags chosen), or if they are, drops it.
  public func toggleFilterTag(_ tagID: TagID) {
    var narrowed = filter
    if !narrowed.tags.insert(tagID).inserted { narrowed.tags.remove(tagID) }
    filter = narrowed
  }

  /// Narrows the lists to the tasks with the priority too (any of those chosen), `nil` being none, or drops it.
  public func toggleFilterPriority(_ priority: Priority?) {
    var narrowed = filter
    if !narrowed.priorities.insert(priority).inserted { narrowed.priorities.remove(priority) }
    filter = narrowed
  }

  /// Narrows the lists to the tasks due in the range too (any of those chosen), or drops it.
  public func toggleFilterDue(_ range: DueRange) {
    var narrowed = filter
    if !narrowed.due.insert(range).inserted { narrowed.due.remove(range) }
    filter = narrowed
  }

  /// Narrows the lists to the tasks in the mode too (any of those chosen), or drops it.
  public func toggleFilterMode(_ mode: TaskMode) {
    var narrowed = filter
    if !narrowed.modes.insert(mode).inserted { narrowed.modes.remove(mode) }
    filter = narrowed
  }

  /// Whether the item is listed under the filter: it passes on its own or, for a project, something in it does.
  func passesFilter(_ id: TaskID) -> Bool {
    filter.isEmpty || state.isShown(id, matching: filter, today: clock())
  }

  /// Drops the filter when the view changes, so one set in Tags does not silently hide tasks in the Inbox.
  func dropFilter(whenLeaving section: NavigationSection) {
    if section != self.section, isFiltering { clearFilter() }
  }

  /// Whether the projects view has a column of results at its left: while something is searched for or filtered.
  public var showsFilterResults: Bool { section == .projects && isFiltering }

  /// Every task and project of the context that passes the filter on its own, in capture order.
  public var filterResults: [TaskItem] {
    guard showsFilterResults else { return [] }
    return observing { $0.matchingItems(in: currentContext, matching: filter, today: clock()) }
  }

  /// Opens a result in the columns: its project path, with a task picked. The filter stays.
  public func showResult(_ id: TaskID) {
    guard let item = filterResults.first(where: { $0.id == id }) else { return }
    if item.kind != nil {
      open(.project(id))
    } else {
      reveal(item)
    }
  }

  /// The projects an item is filed in, from the top, as text; `nil` for an item at the top level.
  public func location(of item: TaskItem) -> String? {
    var titles: [String] = []
    var current = item.parentID
    // The count stops a loop in a log that nests projects in a circle.
    while let id = current, titles.count < 64, let project = projects.first(where: { $0.id == id }) {
      titles.insert(project.title, at: 0)
      current = project.parentID
    }
    return titles.isEmpty ? nil : titles.joined(separator: " › ")
  }
}
