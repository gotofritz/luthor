import Foundation
import LuthorDomain

// The properties of the view models, forwarded: the models hold the state, so a view reads one view's state
// without being told of another's, and these keep every caller as it was. In their own file (SwiftLint
// type_body_length) rather than suppressed.
extension LibraryViewModel {
  public internal(set) var today: CalendarDate {
    get { dayModel.today }
    set { dayModel.today = newValue }
  }
  public internal(set) var planDate: CalendarDate {
    get { dayModel.planDate }
    set { dayModel.planDate = newValue }
  }
  public internal(set) var plan: DayPlan {
    get { dayModel.plan }
    set { dayModel.plan = newValue }
  }
  public internal(set) var waiting: [WaitingItem] {
    get { dayModel.waiting }
    set { dayModel.waiting = newValue }
  }
  /// The ended blocks the review does not tick: the exceptions, which carry over.
  public internal(set) var declinedBlocks: Set<BlockID> {
    get { dayModel.declinedBlocks }
    set { dayModel.declinedBlocks = newValue }
  }

  public internal(set) var review: DayReview {
    get { dayModel.review }
    set { dayModel.review = newValue }
  }
  public internal(set) var carryOver: [CarryOverEntry] {
    get { dayModel.carryOver }
    set { dayModel.carryOver = newValue }
  }
  public internal(set) var calendarDays: [CalendarDay] {
    get { dayModel.calendarDays }
    set { dayModel.calendarDays = newValue }
  }
  public internal(set) var calendarDate: CalendarDate? {
    get { dayModel.calendarDate }
    set { dayModel.calendarDate = newValue }
  }
  public internal(set) var calendarEntries: [CalendarEntry] {
    get { dayModel.calendarEntries }
    set { dayModel.calendarEntries = newValue }
  }
  public var draggedTaskID: TaskID? {
    get { dayModel.draggedTaskID }
    set { dayModel.draggedTaskID = newValue }
  }
  public var draggedBlockID: BlockID? {
    get { dayModel.draggedBlockID }
    set { dayModel.draggedBlockID = newValue }
  }
  public var blockPreview: DayBlock? {
    get { dayModel.blockPreview }
    set { dayModel.blockPreview = newValue }
  }
  public var dragPreview: (taskID: TaskID, minute: Int)? {
    get { dayModel.dragPreview }
    set { dayModel.dragPreview = newValue }
  }
  /// The minute of the day shown that the hour grid is asked to bring to its middle; `nil` when it has none to show.
  public internal(set) var gridReveal: GridReveal? {
    get { dayModel.gridReveal }
    set { dayModel.gridReveal = newValue }
  }
  var hoveredBlockID: BlockID? {
    get { dayModel.hoveredBlockID }
    set { dayModel.hoveredBlockID = newValue }
  }
  var hoveredEntryID: EntryID? {
    get { dayModel.hoveredEntryID }
    set { dayModel.hoveredEntryID = newValue }
  }
  public internal(set) var tags: [TagItem] {
    get { tagsModel.tags }
    set { tagsModel.tags = newValue }
  }
  public internal(set) var tagTaskCounts: [TagID: Int] {
    get { tagsModel.tagTaskCounts }
    set { tagsModel.tagTaskCounts = newValue }
  }
  public internal(set) var selectedTagID: TagID? {
    get { tagsModel.selectedTagID }
    set { tagsModel.selectedTagID = newValue }
  }
  public internal(set) var projectReview: [ProjectReviewItem] {
    get { reviewModel.projectReview }
    set { reviewModel.projectReview = newValue }
  }
  public internal(set) var reviewProjectID: TaskID? {
    get { reviewModel.reviewProjectID }
    set { reviewModel.reviewProjectID = newValue }
  }
  public internal(set) var reviewDefault: ReviewInterval {
    get { reviewModel.reviewDefault }
    set { reviewModel.reviewDefault = newValue }
  }
  public internal(set) var contexts: [ContextItem] {
    get { settingsModel.contexts }
    set { settingsModel.contexts = newValue }
  }
  public internal(set) var contextBeingEdited: ContextID? {
    get { settingsModel.contextBeingEdited }
    set { settingsModel.contextBeingEdited = newValue }
  }
  public internal(set) var globalSettings: Settings {
    get { settingsModel.globalSettings }
    set { settingsModel.globalSettings = newValue }
  }
  public internal(set) var tips: [TipItem] {
    get { settingsModel.tips }
    set { settingsModel.tips = newValue }
  }
  public internal(set) var calendarRemovalOffers: [String: CalendarImportSession] {
    get { settingsModel.calendarRemovalOffers }
    set { settingsModel.calendarRemovalOffers = newValue }
  }
  var calendarFetchedAt: [String: Date] {
    get { settingsModel.calendarFetchedAt }
    set { settingsModel.calendarFetchedAt = newValue }
  }
  var calendarsFetching: Set<String> {
    get { settingsModel.calendarsFetching }
    set { settingsModel.calendarsFetching = newValue }
  }
  public internal(set) var tipsEnabled: Bool {
    get { settingsModel.tipsEnabled }
    set { settingsModel.tipsEnabled = newValue }
  }
  public internal(set) var tip: TipItem? {
    get { settingsModel.tip }
    set { settingsModel.tip = newValue }
  }
  public internal(set) var previewedTipID: TipID? {
    get { settingsModel.previewedTipID }
    set { settingsModel.previewedTipID = newValue }
  }
  /// How a tip is picked: an index below the count it is given; random unless a test says otherwise.
  public var pickTip: (Int) -> Int {
    get { settingsModel.pickTip }
    set { settingsModel.pickTip = newValue }
  }
  public internal(set) var contextSettings: Settings {
    get { settingsModel.contextSettings }
    set { settingsModel.contextSettings = newValue }
  }
  public internal(set) var settingsByContext: [ContextID: Settings] {
    get { settingsModel.settingsByContext }
    set { settingsModel.settingsByContext = newValue }
  }
  public internal(set) var overriddenKeysByContext: [ContextID: Set<SettingKey>] {
    get { settingsModel.overriddenKeysByContext }
    set { settingsModel.overriddenKeysByContext = newValue }
  }
  public internal(set) var defaultContextID: ContextID {
    get { settingsModel.defaultContextID }
    set { settingsModel.defaultContextID = newValue }
  }
  public internal(set) var projects: [Project] {
    get { browserModel.projects }
    set { browserModel.projects = newValue }
  }
  public internal(set) var knownProjects: [Project] {
    get { browserModel.knownProjects }
    set { browserModel.knownProjects = newValue }
  }
  public internal(set) var shownProject: Project? {
    get { browserModel.shownProject }
    set { browserModel.shownProject = newValue }
  }
  public internal(set) var columns: [ProjectColumn] {
    get { browserModel.columns }
    set { browserModel.columns = newValue }
  }
  public internal(set) var path: [TaskID] {
    get { browserModel.path }
    set { browserModel.path = newValue }
  }
  public internal(set) var listSorts: [String: ListSort] {
    get { browserModel.listSorts }
    set { browserModel.listSorts = newValue }
  }
  public internal(set) var listColumns: [String: Set<ListColumn>] {
    get { browserModel.listColumns }
    set { browserModel.listColumns = newValue }
  }
  public internal(set) var futureWindows: [String: FutureWindow] {
    get { browserModel.futureWindows }
    set { browserModel.futureWindows = newValue }
  }
  public internal(set) var completedWindows: [String: CompletedWindow] {
    get { browserModel.completedWindows }
    set { browserModel.completedWindows = newValue }
  }
  public internal(set) var columnWidths: [String: Double] {
    get { browserModel.columnWidths }
    set { browserModel.columnWidths = newValue }
  }
  public internal(set) var tasks: [TaskItem] {
    get { listedModel.tasks }
    set { listedModel.tasks = newValue }
  }
  public internal(set) var nextActions: Set<TaskID> {
    get { listedModel.nextActions }
    set { listedModel.nextActions = newValue }
  }
  public internal(set) var completedTaskIDs: Set<TaskID> {
    get { listedModel.completedTaskIDs }
    set { listedModel.completedTaskIDs = newValue }
  }
  public internal(set) var completedProjectIDs: Set<TaskID> {
    get { listedModel.completedProjectIDs }
    set { listedModel.completedProjectIDs = newValue }
  }
  public internal(set) var droppedTaskIDs: Set<TaskID> {
    get { listedModel.droppedTaskIDs }
    set { listedModel.droppedTaskIDs = newValue }
  }
  public internal(set) var droppedProjectIDs: Set<TaskID> {
    get { listedModel.droppedProjectIDs }
    set { listedModel.droppedProjectIDs = newValue }
  }
  public internal(set) var reopenableTaskIDs: Set<TaskID> {
    get { listedModel.reopenableTaskIDs }
    set { listedModel.reopenableTaskIDs = newValue }
  }
  public internal(set) var reopenableProjectIDs: Set<TaskID> {
    get { listedModel.reopenableProjectIDs }
    set { listedModel.reopenableProjectIDs = newValue }
  }
  public internal(set) var multiSelection: Set<TaskID> {
    get { selectionModel.multiSelection }
    set { selectionModel.multiSelection = newValue }
  }
  public internal(set) var projectCardOpen: Bool {
    get { selectionModel.projectCardOpen }
    set { selectionModel.projectCardOpen = newValue }
  }
  public internal(set) var editingCard: CardTarget? {
    get { selectionModel.editingCard }
    set { selectionModel.editingCard = newValue }
  }
  public internal(set) var newItem: NewItemDraft? {
    get { selectionModel.newItem }
    set { selectionModel.newItem = newValue }
  }
  var newItemsStarted: Int {
    get { selectionModel.newItemsStarted }
    set { selectionModel.newItemsStarted = newValue }
  }
  public var delegatingTaskID: TaskID? {
    get { selectionModel.delegatingTaskID }
    set { selectionModel.delegatingTaskID = newValue }
  }
  var inboxKeptID: TaskID? { selectionModel.inboxKeptID }
  /// The task picked, whose card is shown. Picking another closes the card being edited and the item being added,
  /// and picking one closes the project card and the tasks picked together.
  public var selection: TaskID? {
    get { selectionModel.selection }
    set {
      let before = selectionModel.selection
      selectionModel.selection = newValue
      // A task picked outside the list, on the hour grid, is brought into view in it.
      if let newValue, section == .today, !selectionModel.isPickingInList { requestListScroll(to: newValue) }
      if newValue != before {
        let keptAfterFiling = before.flatMap { id in tasks.first { $0.id == id && $0.parentID != nil } }
        selectionModel.inboxKeptID = section == .inbox ? newValue : nil
        // A task filed while its card was open leaves the inbox now that another is picked.
        if keptAfterFiling != nil, section == .inbox { present() }
        editingCard = nil
        newItem = nil
      }
      if newValue != nil {
        projectCardOpen = false
        multiSelection = []
      }
    }
  }
}
