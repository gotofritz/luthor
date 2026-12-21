import Foundation
import LuthorDomain
import LuthorStore
import Observation

/// The main window: one context at a time, with the sidebar of its inbox and projects, the open tasks of
/// the one shown, the capture fields and the keyboard selection. Everything listed comes from the
/// current context's state, so nothing of another context is ever shown.
///
/// An action runs on the state held and applies the events it writes to it, so it does not read the log. Events
/// another process appended are seen by `reload`, which the window calls when the log file changes, and new events
/// follow the highest Lamport counter seen.
@MainActor
@Observable
public final class LibraryViewModel {
  /// The one context the window shows; nothing from another context is ever listed.
  public internal(set) var currentContext: ContextID
  /// The view the navigation rail has picked.
  public internal(set) var section = NavigationSection.inbox
  public internal(set) var sidebarSelection: SidebarItem = .inbox
  /// The priorities picked in the priorities section, `nil` being no priority; the list shows the tasks of
  /// all of them.
  public internal(set) var selectedPriorities: Set<Priority?> = []
  /// What the lists are narrowed to; nothing is, until it is set. A way of looking, never written to the log.
  public var filter = TaskFilter() {
    didSet { present() }
  }
  public var draft = ""
  public internal(set) var errorMessage: String?
  /// Lines of the log that could not be read, left out of what is shown; empty when the log is sound.
  public internal(set) var logProblems: [LogProblem] = []
  /// The calendars subscribed to on this Mac (`LibraryViewModel+CalendarSources.swift`), listed here without their
  /// secret addresses, which `calendarURLs` holds.
  public internal(set) var calendarSources: [CalendarSource] = []

  let log: any EventLog
  let calendarURLs: any CalendarURLVault
  let calendarFetcher: any CalendarFetching
  let injectedToday: (() -> CalendarDate)?
  let injectedMinutes: (() -> Int)?
  let systemClock: SystemClock
  let unboundCommands: Commands
  @ObservationIgnored var state = LibraryState.replay([])
  /// The highest Lamport counter of the log as last read or written here.
  @ObservationIgnored var lastLamport: UInt64 = 0
  /// The log's change token as of the state held, so an action reads the log only when it has changed since.
  @ObservationIgnored var loggedToken: String?
  /// The events `state` was replayed from, and how far the log was read, so what is appended later is folded in
  /// without reading the log again from its start.
  @ObservationIgnored var held = HeldLog()
  /// Where the state is saved for the next start, if it is.
  @ObservationIgnored let snapshots: StateSnapshotFile?
  /// The commands run in this session that can be taken back, the latest last, and those undone that can be done
  /// again. Unlimited; a new command empties the second. Both are lost on quit, as nothing of them is written.
  var undoSteps: [UndoStep] = []
  /// The steps of the commands run so far inside `groupingUndo`, to be kept as one; `nil` outside one.
  var undoGroup: [UndoStep]?
  var redoSteps: [UndoStep] = []
  /// Counts the changes of `state` and `held`, so a read made off the main actor knows if they moved on.
  @ObservationIgnored var generation = 0
  /// The state of the views that have a lot of it of their own, kept apart; `LibraryViewModel+ViewStates.swift`
  /// forwards their properties, so a view reads them as ever.
  let dayModel: DayModel
  let tagsModel = TagsModel()
  let reviewModel = WeeklyReviewModel()
  let settingsModel = SettingsModel()
  let browserModel = BrowserModel()
  let listedModel = ListedModel()
  let selectionModel = SelectionModel()
  /// Counts the replays of the log. `state` is not observed, so a view reads it through `observing(_:)`, which reads
  /// this too, and the view is told when the log changes.
  var revision = 0
  @ObservationIgnored var layouts = DayLayoutCache()

  /// Called with every list's columns after a header turns one on or off, for the app to keep them per device.
  public var onListColumnsChanged: (([String: Set<ListColumn>]) -> Void)?
  /// Called with every view's window on future tasks after a header chooses one, for the app to keep them per device.
  public var onFutureWindowsChanged: (([String: FutureWindow]) -> Void)?
  /// Called with every view's window on completed tasks after a header chooses one, for the app to keep them per device.
  public var onCompletedWindowsChanged: (([String: CompletedWindow]) -> Void)?
  /// Called with every column's width after one is resized, for the app to keep them per device.
  public var onColumnWidthsChanged: (([String: Double]) -> Void)?
  /// Called with the choice of Keep original duration after a dialog changes it, for the app to keep it per device.
  public var onRespectsEstimateChanged: ((Bool) -> Void)?
  /// Called with the list of subscribed calendars after one is added or removed, for the app to keep it per device.
  public var onCalendarSourcesChanged: (([CalendarSource]) -> Void)?
  /// Called with a line of text when something goes wrong with the log (unreadable lines, a read that fails), once
  /// for each change, for the app to keep in its diagnostics log. Never carries the text of a task.
  public var onDiagnostic: ((String) -> Void)?
  /// Whether Developer mode is on, asked each time a `debug` line could be written, so that nothing is built while
  /// it is off.
  public var isDeveloperMode: () -> Bool = { false }
  /// Whether Keep original duration is ticked when Edit Times opens: what it was left at the last time.
  public internal(set) var respectsEstimate = true

  /// `today` and `now` tell the day and the minutes since it began; by default the system clock and "Day changes at" do.
  public init(
    log: any EventLog,
    commands: Commands,
    context: ContextID = .default,
    today: (() -> CalendarDate)? = nil,
    now: (() -> Int)? = nil,
    instant: @escaping () -> Date = { Date() },
    timeZone: TimeZone = .current,
    listColumns: [String: Set<ListColumn>] = [:],
    columnWidths: [String: Double] = [:],
    futureWindows: [String: FutureWindow] = [:],
    completedWindows: [String: CompletedWindow] = [:],
    respectsEstimate: Bool = true,
    calendarSources: [CalendarSource] = [],
    calendarURLs: any CalendarURLVault = InMemoryCalendarURLVault(),
    calendarFetcher: any CalendarFetching = UnavailableCalendarFetcher(),
    snapshots: StateSnapshotFile? = nil
  ) {
    self.log = log
    self.snapshots = snapshots
    self.calendarSources = calendarSources
    self.calendarURLs = calendarURLs
    self.calendarFetcher = calendarFetcher
    unboundCommands = commands
    injectedToday = today
    injectedMinutes = now
    systemClock = SystemClock(instant: instant, timeZone: timeZone)
    currentContext = context
    let day = today?() ?? systemClock.today(dayChangesAt: Settings.defaultDayChangesAt)
    dayModel = DayModel(context: context, day: day)
    browserModel.listColumns = listColumns
    browserModel.columnWidths = columnWidths
    browserModel.futureWindows = futureWindows
    browserModel.completedWindows = completedWindows
    self.respectsEstimate = respectsEstimate
  }

  /// Shows another context, at its inbox, with no task selected.
  public func showContext(_ contextID: ContextID) {
    filter = TaskFilter()
    currentContext = contextID
    section = .inbox
    sidebarSelection = .inbox
    selection = nil
    editingCard = nil
    newItem = nil
    projectCardOpen = false
    present()
  }

  /// Creates a context and shows it. A blank name, or one another context has, creates nothing.
  public func createContext(named name: String) {
    let created = perform { (log) throws(CommandError) in try commands.createContext(name: name, log: log) }
    for case .contextCreated(let context) in created.map(\.payload) {
      showContext(context.contextID)
    }
  }

  /// Creates a context from the settings view and picks it there, to be edited, without leaving the settings or
  /// switching the window to it. A blank name, or one another context has, creates nothing.
  public func addContextInSettings(named name: String) {
    let created = perform { (log) throws(CommandError) in try commands.createContext(name: name, log: log) }
    for case .contextCreated(let context) in created.map(\.payload) {
      contextBeingEdited = context.contextID
    }
  }

  /// Renames a context. A blank name, or one another context has, changes nothing.
  public func renameContext(_ contextID: ContextID, to name: String) {
    perform { (log) throws(CommandError) in try commands.renameContext(contextID, to: name, log: log) }
  }

  /// Deletes a context with everything in it, for good: it cannot be undone, so the steps kept for Undo go too.
  /// If the window was showing this context, presenting falls back to the default context. The only context there is cannot be deleted.
  public func deleteContext(_ contextID: ContextID) {
    let deleted = perform(recordsUndo: false) { (log) throws(CommandError) in
      try commands.deleteContext(contextID, log: log)
    }
    guard !deleted.isEmpty else { return }
    undoSteps = []
    redoSteps = []
    if contextBeingEdited == contextID { contextBeingEdited = nil }
  }

  /// Takes a task across to another context, into its inbox.
  public func move(_ taskID: TaskID, toContext contextID: ContextID) {
    perform { (log) throws(CommandError) in try commands.move(taskID: taskID, toContext: contextID, log: log) }
  }

  /// Takes the selected task across to another context and selects the one that takes its place.
  public func moveSelected(toContext contextID: ContextID) {
    replaceSelected { move($0, toContext: contextID) }
  }

  /// Takes a project and its open tasks across to another context. If the sidebar showed it, it shows the
  /// inbox again.
  public func moveProject(_ projectID: TaskID, toContext contextID: ContextID) {
    perform { (log) throws(CommandError) in try commands.move(projectID: projectID, toContext: contextID, log: log) }
  }

  /// What a project carries when dragged, so a drop can tell it from a task.
  public static func dragPayload(for projectID: TaskID) -> String {
    projectPayloadPrefix + projectID.rawValue
  }

  private static let projectPayloadPrefix = "project:"

  /// Handles payloads dropped on a project, or on the first column (`nil`): a project is nested there or
  /// made top-level, a task is filed into the project, or taken out of its project. Returns whether anything
  /// was dropped.
  @discardableResult
  public func drop(_ payloads: [String], on target: TaskID?) -> Bool {
    for payload in payloads {
      if payload.hasPrefix(Self.projectPayloadPrefix) {
        nest(TaskID(String(payload.dropFirst(Self.projectPayloadPrefix.count))), under: target)
      } else {
        file(TaskID(payload), into: target)
      }
    }
    return !payloads.isEmpty
  }

  /// Nests a project in another, or with no parent makes it top-level. Nesting it under itself or one of
  /// its own sub-projects changes nothing.
  public func nest(_ projectID: TaskID, under parentID: TaskID?) {
    perform { (log) throws(CommandError) in try commands.move(projectID: projectID, under: parentID, log: log) }
  }

  /// Captures the draft as a new task. A blank draft captures nothing; a failed write keeps the draft.
  public func submit() {
    addTask(titled: draft, to: captureProjectID)
    if errorMessage == nil { draft = "" }
  }

  /// Shows the inbox or a project, with no task selected.
  public func open(_ item: SidebarItem) {
    switch item {
    case .inbox:
      dropFilter(whenLeaving: .inbox)
      section = .inbox
    case .project:
      dropFilter(whenLeaving: .projects)
      section = .projects
    }
    sidebarSelection = item
    selection = nil
    editingCard = nil
    newItem = nil
    projectCardOpen = false
    present()
  }

  /// Shows a section of the navigation rail, with no task selected. Leaving the projects closes the
  /// project shown.
  public func show(_ section: NavigationSection) {
    dropFilter(whenLeaving: section)
    self.section = section
    contextBeingEdited = nil
    if section != .projects { sidebarSelection = .inbox }
    selection = nil
    editingCard = nil
    newItem = nil
    projectCardOpen = false
    present()
  }

  /// The rows of the priorities section: the priorities, most urgent first, then no priority (`nil`).
  public static let priorityRows: [Priority?] = Priority.allCases.map { Optional($0) } + [nil]

  /// Picks exactly these priorities, as the list does for a click (one), a shift-click (a range) or a
  /// command-click (one added or dropped).
  public func selectPriorities(_ priorities: Set<Priority?>) {
    selectedPriorities = priorities
    present()
  }

  /// Picks a priority or, if it is picked, drops it. The others stay as they are.
  public func togglePriority(_ priority: Priority?) {
    if !selectedPriorities.insert(priority).inserted { selectedPriorities.remove(priority) }
    present()
  }

  /// Gives a task a priority, or with `nil` clears it.
  public func prioritize(_ taskID: TaskID, as priority: Priority?) {
    perform { (log) throws(CommandError) in try commands.prioritize(taskID: taskID, as: priority, log: log) }
  }

  /// Gives the selected task a priority, or with `nil` clears it.
  public func prioritizeSelected(as priority: Priority?) {
    guard let selected = selection else { return }
    prioritize(selected, as: priority)
  }

  /// Gives a task an estimate in minutes, or with `nil` clears it.
  public func estimate(_ taskID: TaskID, as minutes: Int?) {
    let day = today
    perform { (log) throws(CommandError) in
      try commands.estimate(taskID: taskID, as: minutes, today: day, log: log)
    }
  }

  /// Gives the selected task an estimate in minutes, or with `nil` clears it.
  public func estimateSelected(as minutes: Int?) {
    guard let selected = selection else { return }
    estimate(selected, as: minutes)
  }

  /// Files a task into a project, or with `nil` takes it out of its project.
  public func file(_ taskID: TaskID, into projectID: TaskID?) {
    perform { (log) throws(CommandError) in try commands.move(taskID: taskID, to: projectID, log: log) }
  }

  /// Files the selected task and selects the one that takes its place in the list.
  public func fileSelected(into projectID: TaskID) {
    replaceSelected { file($0, into: projectID) }
  }

  /// Completes a project and its open tasks. If it repeats, the next one is made, due by its rule as of today.
  /// If the sidebar showed it, it shows the inbox again.
  public func completeProject(_ projectID: TaskID) {
    let day = clock()
    perform { (log) throws(CommandError) in try commands.completeProject(projectID, today: day, log: log) }
  }

  /// Opens a completed task again; a task that its project's completion took along stays completed.
  public func reopen(_ taskID: TaskID) {
    perform { (log) throws(CommandError) in try commands.reopen(taskID: taskID, log: log) }
  }

  /// Opens a completed project again, with what its completion took along.
  public func reopenProject(_ projectID: TaskID) {
    perform { (log) throws(CommandError) in try commands.reopenProject(projectID, log: log) }
  }

  /// Gives a task another title. A blank title changes nothing.
  public func rename(_ taskID: TaskID, to title: String) {
    perform { (log) throws(CommandError) in try commands.rename(taskID: taskID, to: title, log: log) }
  }

  /// Sets the notes of a task, or with blank text clears them.
  public func setNotes(_ taskID: TaskID, to notes: String) {
    perform { (log) throws(CommandError) in try commands.setNotes(taskID: taskID, to: notes, log: log) }
  }

  /// Gives a project another title. A blank title changes nothing.
  public func renameProject(_ projectID: TaskID, to title: String) {
    perform { (log) throws(CommandError) in try commands.renameProject(projectID, to: title, log: log) }
  }

  /// Makes a project sequential or parallel.
  public func setKind(of projectID: TaskID, to kind: ProjectKind) {
    perform { (log) throws(CommandError) in try commands.setKind(of: projectID, to: kind, log: log) }
  }

  /// Sets the notes of a project, or with blank text clears them.
  public func setNotes(ofProject projectID: TaskID, to notes: String) {
    perform { (log) throws(CommandError) in try commands.setNotes(ofProject: projectID, to: notes, log: log) }
  }

  /// Completes a task. A task with a repeat rule stays open and logs an entry for today, and is due by the rule as
  /// of today.
  public func complete(_ taskID: TaskID) {
    let day = clock()
    let minute = minuteClock()
    pinPlace(of: taskID)
    perform { (log) throws(CommandError) in
      try commands.complete(taskID: taskID, today: day, atMinute: minute, log: log)
    }
  }

  /// Log Done: logs that the task was done today with an entry, and it stays open. For a standing job that has no
  /// repeat rule.
  public func logDone(_ taskID: TaskID) {
    let day = clock()
    let minute = minuteClock()
    pinPlace(of: taskID)
    perform { (log) throws(CommandError) in
      try commands.logDone(taskID: taskID, today: day, atMinute: minute, log: log)
    }
  }

  /// Moves the selection up (negative) or down (positive), stopping at the ends. With nothing selected,
  /// down selects the first task and up the last.
  public func moveSelection(by offset: Int) {
    guard let current = selection.flatMap(index(of:)) else {
      selection = (offset < 0 ? tasks.last : tasks.first)?.id
      return
    }
    selection = tasks[min(max(current + offset, 0), tasks.count - 1)].id
  }

  /// Completes the selected task and selects the one that takes its place in the list.
  public func completeSelected() {
    replaceSelected(complete)
  }
}
