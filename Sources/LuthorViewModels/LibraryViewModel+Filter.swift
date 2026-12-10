import LuthorDomain

// The filter over the lists on screen, set from the bar next to the search box. In its own file (SwiftLint
// file_length) rather than suppressed.
extension LibraryViewModel {
  /// Whether anything narrows the lists; blank search text does not.
  public var isFiltering: Bool { !filter.isEmpty }

  /// Whether the filter holds a part the search box does not show (tags, priorities, dates), which the chips list.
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

  /// Whether the item is listed under the filter: it passes on its own or, for a project, something in it does.
  func passesFilter(_ id: TaskID) -> Bool {
    filter.isEmpty || state.isShown(id, matching: filter, today: clock())
  }

  /// Drops the filter when the view changes, so one set in Tags does not silently hide tasks in the Inbox.
  func dropFilter(whenLeaving section: NavigationSection) {
    if section != self.section, isFiltering { clearFilter() }
  }
}
