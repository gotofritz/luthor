import LuthorDomain

/// How far back the completed tasks and projects of a list reach, chosen from the popover of its header. Like a
/// sort, it is only a way of showing the list and writes nothing to the log.
public enum CompletedWindow: String, CaseIterable, Codable, Sendable {
  case all
  case pastDay
  case past3Days
  case pastWeek
  case none

  public var label: String {
    switch self {
    case .all: "All"
    case .pastDay: "Past day"
    case .past3Days: "Past 3 days"
    case .pastWeek: "Past week"
    case .none: "None"
    }
  }

  /// Whether an item completed on `day` is listed. A dropped item, and a completion from before the day was
  /// kept, have no day: only `all` lists them.
  func includes(completedOn day: CalendarDate?, today: CalendarDate) -> Bool {
    let days: Int
    switch self {
    case .all: return true
    case .none: return false
    case .pastDay: days = 1
    case .past3Days: days = 3
    case .pastWeek: days = 7
    }
    guard let day else { return false }
    return day >= today.adding(days: -days)
  }
}

extension LibraryViewModel {
  /// How far back the completed and dropped tasks and projects listed too, dimmed, after the open ones, reach in
  /// the view shown; none until a window is chosen. Each view keeps its own (`completedWindow(ofList:)`).
  public var completedWindow: CompletedWindow {
    get { completedWindow(ofList: completedListID) }
    set { setCompletedWindow(newValue, ofList: completedListID) }
  }
  /// Whether any completed and dropped items are listed in the view shown; turning it on lists all of them.
  public var showCompleted: Bool {
    get { completedWindow != .none }
    set { if newValue != showCompleted { completedWindow = newValue ? .all : .none } }
  }
  /// How far back the completed items of the view the list is in reach; none until a header chooses.
  public func completedWindow(ofList listID: String) -> CompletedWindow {
    completedWindows[view(ofList: listID)] ?? .none
  }

  /// Sets the window of the view the list is in; the other views keep theirs.
  public func setCompletedWindow(_ window: CompletedWindow, ofList listID: String) {
    completedWindows[view(ofList: listID)] = window == .none ? nil : window
    onCompletedWindowsChanged?(completedWindows)
    present()
  }

  /// The ID of a list of the view shown, which keeps its completed window: the Projects view is one view, the
  /// others have a list of their own.
  var completedListID: String {
    switch section {
    case .projects: "top"
    case .priorities: Self.prioritiesListID
    case .today: Self.candidatesListID
    default: taskListID
    }
  }

  /// Whether the list can show completed tasks, so that its header offers a window: the lists of the inbox, the
  /// projects, the priorities and the project the weekly review picked. The other views list nothing done
  /// beside the open tasks (the daily review has its own Done column).
  public func listsCompleted(ofList listID: String) -> Bool {
    switch view(ofList: listID) {
    case "projects", Self.prioritiesListID, "tasks-inbox", "tasks-weeklyReview": true
    default: false
    }
  }

  /// Dates the completions that have no day (see `Commands.dateOldCompletions`), so the Completed Tasks window
  /// reaches them. Meant to be run once.
  public func dateOldCompletions() {
    let day = clock()
    perform { (log) throws(CommandError) in try commands.dateOldCompletions(today: day, log: log) }
  }
}
