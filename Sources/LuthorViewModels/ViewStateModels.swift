import Foundation
import LuthorDomain
import Observation

// The state of the views that have a lot of it of their own, each in a class of its own so a view that reads one
// is told only of changes there. `LibraryViewModel` holds one of each and forwards their properties
// (LibraryViewModel+ViewStates.swift), so views and tests read them as before.

/// What Today, the day calendar and the review show: the day, its plan, and the drag in progress.
@MainActor
@Observable
final class DayModel {
  /// The day it is by the clock as of the last refresh, the day whose plan Today shows, that plan (planned
  /// tasks, candidates) for the current context, and the context's delegated tasks, longest wait first.
  var today: CalendarDate
  var planDate: CalendarDate
  var plan: DayPlan
  var waiting: [WaitingItem] = []
  /// The review of the day shown, and the open tasks planned for an earlier day than today, which wait at
  /// the top of Today until each is decided.
  var review: DayReview
  var carryOver: [CarryOverEntry] = []
  /// The ended blocks the review is not to tick: the exceptions the user unticked. They are ticked unless in here.
  var declinedBlocks: Set<BlockID> = []
  /// The calendar's days around today with their marks, the day picked on it (`nil` until one is) and that
  /// day's tasks: the ones planned for it, then those only due on it.
  var calendarDays: [CalendarDay] = []
  var calendarDate: CalendarDate?
  var calendarEntries: [CalendarEntry] = []
  /// The task and block being dragged on the day calendar, set when the drag starts.
  var draggedTaskID: TaskID?
  var draggedBlockID: BlockID?
  /// How many minutes below the top of the dragged block the pointer took hold of it; `nil` until the drag has
  /// been over the day.
  var dragGrab: Int?
  /// While something is dragged over the day, where it would land: the others show making room.
  var blockPreview: DayBlock?
  var dragPreview: (taskID: TaskID, minute: Int)?
  /// The block or entry the pointer is over; the entry or block it belongs to shows highlighted.
  var hoveredBlockID: BlockID?
  var hoveredEntryID: EntryID?
  /// What the hour grid is asked to bring to its middle, until it has; never written to the log.
  var gridReveal: GridReveal?
  var revealCount = 0

  init(context: ContextID, day: CalendarDate) {
    today = day
    planDate = day
    plan = LibraryState.replay([]).plan(for: context, on: day, today: day)
    review = LibraryState.replay([]).dayReview(for: context, on: day, today: day)
  }
}

/// A request to the hour grid to scroll a minute of the day shown to its middle. `token` differs for each request, so
/// asking for the same minute twice scrolls twice.
public struct GridReveal: Equatable, Sendable {
  public let minute: Int
  public let token: Int
}

/// The tags of the context in creation order, how many open tasks each carries, and the one picked in the Tags view
/// (`nil` until one is), whose open tasks that view lists.
@MainActor
@Observable
final class TagsModel {
  var tags: [TagItem] = []
  var tagTaskCounts: [TagID: Int] = [:]
  var selectedTagID: TagID?
}

/// The weekly review: the projects of the context whose review is due, the longest overdue first, the one picked
/// (`nil` while none is due), and how often projects are reviewed unless they say otherwise.
@MainActor
@Observable
final class WeeklyReviewModel {
  var projectReview: [ProjectReviewItem] = []
  var reviewProjectID: TaskID?
  var reviewDefault = ReviewInterval.weekly
}

/// The contexts and the settings: every context, the one the settings view is editing, the settings with no override and
/// those `currentContext` plans with, and the settings of every context for a screen that shows one other than the context shown.
@MainActor
@Observable
final class SettingsModel {
  var contexts: [ContextItem] = []
  var contextBeingEdited: ContextID?
  var globalSettings = LibraryState.replay([]).globalSettings
  var contextSettings = LibraryState.replay([]).settings(for: .default)
  var settingsByContext: [ContextID: Settings] = [:]
  var overriddenKeysByContext: [ContextID: Set<SettingKey>] = [:]
  var defaultContextID = ContextID.default
  /// The tips in the list, whether the header shows them, and the one it shows today (`nil` for none).
  var tips: [TipItem] = []
  var tipsEnabled = true
  var tip: TipItem?
  /// The tip an eye button put in the header for a look, which is not recorded; and how a tip is picked: an index
  /// below the count it is given.
  var previewedTipID: TipID?
  var pickTip: (Int) -> Int = { Int.random(in: 0..<max($0, 1)) }
  /// For each subscribed calendar an automatic refresh found events missing from, the import that ran, holding them
  /// until the user confirms their removal or keeps them (`LibraryViewModel+CalendarAutoRefresh.swift`).
  var calendarRemovalOffers: [String: CalendarImportSession] = [:]
  /// When each source was last fetched, successfully or not, and the sources being fetched now; never kept.
  @ObservationIgnored var calendarFetchedAt: [String: Date] = [:]
  @ObservationIgnored var calendarsFetching: Set<String> = []
}

/// The project browser: every active project of the context, those a card can name, the project shown and its path, the
/// columns, and how each list is sorted by its header bar.
@MainActor
@Observable
final class BrowserModel {
  var projects: [Project] = []
  var knownProjects: [Project] = []
  var shownProject: Project?
  var columns: [ProjectColumn] = []
  var path: [TaskID] = []
  var listSorts: [String: ListSort] = [:]
  var listColumns: [String: Set<ListColumn>] = [:]
  var futureWindows: [String: FutureWindow] = [:]
  var completedWindows: [String: CompletedWindow] = [:]
  /// Whether Today's candidates list ends with the tasks done on the day shown.
  var showDoneItems = true
  @ObservationIgnored var onShowDoneItemsChanged: ((Bool) -> Void)?
  /// The widths the columns of the browser were dragged to, by column.
  var columnWidths: [String: Double] = [:]
}

/// The tasks listed, those of them that can be worked on now, and the completed and dropped items listed beside
/// them, with those that can be reopened.
@MainActor
@Observable
final class ListedModel {
  var tasks: [TaskItem] = []
  var nextActions: Set<TaskID> = []
  var completedTaskIDs: Set<TaskID> = []
  var completedProjectIDs: Set<TaskID> = []
  var droppedTaskIDs: Set<TaskID> = []
  var droppedProjectIDs: Set<TaskID> = []
  var reopenableTaskIDs: Set<TaskID> = []
  var reopenableProjectIDs: Set<TaskID> = []
}

/// What is picked and what is being edited: the selected task or tasks, the card open, the item being added, and the
/// task the Delegate dialog asks about.
@MainActor
@Observable
final class SelectionModel {
  var selection: TaskID?
  /// The row the candidates list is asked to scroll to, after a selection made outside it.
  var listScroll: ListScroll?
  /// Set while the list reports its own selection, which needs no scroll.
  var isPickingInList = false
  /// The task picked while the inbox was shown: it stays listed there after it is filed, until another is picked.
  var inboxKeptID: TaskID?
  var multiSelection: Set<TaskID> = []
  var projectCardOpen = false
  var editingCard: CardTarget?
  var newItem: NewItemDraft?
  var newItemsStarted = 0
  var delegatingTaskID: TaskID?
}
