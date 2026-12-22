// Planning: how scheduling, delegating and dropping change the state, and the pure functions that turn it
// into a day's plan. In its own file (SwiftLint file_length) rather than suppressed.
extension LibraryState {
  /// Applies the events that set a day's order, a task's due date, and take a task off its day or
  /// back from the person it was delegated to; any other event changes nothing.
  mutating func applyPlanning(_ payload: EventPayload) {
    switch payload {
    case .dayPlanOrdered(let ordered):
      order(ordered)
    case .dayCapacitySet, .dayHoursSet, .taskDeferUntilSet:
      break
    case .taskStartSet(let start):
      setStart(start)
    case .blockSet, .blockRemoved, .blockTicked:
      applyBlock(payload)
    case .taskDueSet(let due):
      setDue(due)
    case .taskUnscheduled(let unscheduled):
      legacyScheduledDates.removeValue(forKey: unscheduled.taskID)
      taskStarts.removeValue(forKey: unscheduled.taskID)
    case .taskReclaimed(let reclaimed):
      delegations.removeValue(forKey: reclaimed.taskID)
    case .taskScheduled(let scheduled):
      schedule(scheduled)
    case .taskDelegated(let delegated):
      delegate(delegated)
    case .calendarEventImported, .calendarEventRemoved, .calendarEventMatched, .calendarEventUnmatched:
      applyCalendarImport(payload)
    default:
      break
    }
  }

  /// An old log's plan event: it plans nothing now (a task is on the days of its entries), and is only remembered, for
  /// the day a task completed later was planned for. Ignores an item that is not open.
  mutating func schedule(_ scheduled: TaskScheduled) {
    guard requireOpen(scheduled.taskID) else { return }
    legacyScheduledDates[scheduled.taskID] = scheduled.date
    notePlannedEstimate(of: scheduled.taskID)
  }

  /// Keeps a task named twice at its first place. An empty order is none, as it plans the same.
  mutating func order(_ ordered: DayPlanOrdered) {
    var seen = Set<TaskID>()
    let taskIDs = ordered.taskIDs.filter { seen.insert($0).inserted }
    dayOrders[DayKey(contextID: ordered.contextID, date: ordered.date)] = taskIDs.isEmpty ? nil : taskIDs
  }

  /// Ignores a task that is not planned for the day the start was set for.
  mutating func setStart(_ start: TaskStartSet) {
    guard isOn(start.taskID, day: start.date) else { return ignore(.invalidPlacement) }
    if let minute = start.minute, (0..<DayHours.latest).contains(minute) {
      taskStarts[start.taskID] = TaskStart(date: start.date, minute: minute)
    } else {
      taskStarts.removeValue(forKey: start.taskID)
    }
  }

  /// The starts that count: one left on a task that was done, dropped, handed over or moved away is kept by the
  /// reducer but is read by nothing until the task is planned for that day again.
  var liveStarts: [TaskID: TaskStart] {
    taskStarts.filter { isOn($0.key, day: $0.value.date) }
  }

  /// The starts set the old way (before blocks) that still stand, one for each task, in task order: what a rebuilt log
  /// writes in place of the `TaskStartSet` events that led to them, which planning a task again may have undone.
  public var legacyStarts: [TaskStartSet] {
    liveStarts.sorted { $0.key.rawValue < $1.key.rawValue }
      .map { TaskStartSet(taskID: $0.key, date: $0.value.date, minute: $0.value.minute) }
  }

  /// Whether the task has a start set the old way (before blocks) for `date`.
  func hasLegacyStart(of taskID: TaskID, on date: CalendarDate) -> Bool {
    isOn(taskID, day: date) && taskStarts[taskID]?.date == date
  }

  /// The minute after midnight the task starts at on `date`, if it was given one for that day: the start of its
  /// first block, else the start it was set (before blocks).
  public func startMinute(of taskID: TaskID, on date: CalendarDate) -> Int? {
    if let first = blocks(of: taskID, on: date).first { return first.start }
    guard isOn(taskID, day: date), let start = taskStarts[taskID], start.date == date else { return nil }
    return start.minute
  }

  /// Takes the item off its day. Ignores an item that is not open.
  mutating func delegate(_ delegated: TaskDelegated) {
    guard requireOpen(delegated.taskID) else { return }
    delegations[delegated.taskID] = Delegation(
      to: delegated.person, since: delegated.since, followUpDate: delegated.followUpDate)
  }

  /// Forgets the day and the delegation of a task that is completed, dropped or taken to another context.
  mutating func forgetPlanning(of taskID: TaskID) {
    legacyScheduledDates.removeValue(forKey: taskID)
    delegations.removeValue(forKey: taskID)
  }

  /// The days the task is on, earliest first: the dates of its entries that are not ticked and of its blocks that are
  /// not ticked. A task that is not open, or is handed to someone, is on none. Derived from the entries and blocks,
  /// never stored, so correcting them corrects the plan.
  public func plannedDays(of taskID: TaskID) -> [CalendarDate] {
    guard let task = openItem(taskID), delegations[taskID] == nil else { return [] }
    let entryDays = task.entries.filter { $0.isDone != true }.compactMap(\.date)
    let blockDays = blocks(of: taskID).filter { !$0.block.isDone }.map(\.date)
    return Array(Set(entryDays + blockDays)).sorted()
  }

  /// The earliest day the task is on; `nil` if it is on none.
  public func scheduledDate(of taskID: TaskID) -> CalendarDate? {
    plannedDays(of: taskID).first
  }

  /// Whether the task is on `day`: it has an entry not ticked dated so, or a block not ticked there.
  public func isOn(_ taskID: TaskID, day: CalendarDate) -> Bool {
    plannedDays(of: taskID).contains(day)
  }

  /// Who has the task; `nil` unless it is delegated.
  public func delegation(of taskID: TaskID) -> Delegation? {
    delegations[taskID]
  }

  /// The order the user chose for the context's plan on a day; `nil` while none was chosen.
  public func manualOrder(in contextID: ContextID, on date: CalendarDate) -> [TaskID]? {
    dayOrders[DayKey(contextID: contextID, date: date)]
  }

  /// The context's plan for `date`, as of `today`.
  ///
  /// The plan lists the tasks planned for the day: the order the user chose first, then the rest in the
  /// suggested order. The suggestion is deterministic: by urgency, which is the priority's weight (A 0 days,
  /// B 10, C 20, none 30) plus the days left to the due date, hard or target (none counts as 30, one more than 90 days
  /// off as 90, an overdue one as less than zero), then by priority, then the order of the tasks in their
  /// projects, then the order they were captured. Candidates are the clarified open tasks that could be pulled in, and the
  /// unclarified ones whose hard deadline is due, in the same suggested order: no someday task, no task a
  /// sequential project is holding back, no delegated task until its follow-up date. A task planned for another day
  /// comes after all the others. A filter narrows the
  /// candidates only; the tasks planned for the day stay.
  public func plan(
    for contextID: ContextID, on date: CalendarDate, today: CalendarDate, matching filter: TaskFilter = TaskFilter()
  ) -> DayPlan {
    let contextState = context(contextID)
    let planning = settings(for: contextID)
    let dueDates = effectiveDueDates(in: contextState)
    let blocksByTask = taskBlocksByTask(in: contextID, on: date)
    let days = Dictionary(uniqueKeysWithValues: contextState.openTasks.map { ($0.id, plannedDays(of: $0.id)) })
    let ranking = PlanRanking(
      contextState, dueDates: dueDates, on: date,
      elsewhere: Set(days.filter { !$0.value.isEmpty && !$0.value.contains(date) && blocksByTask[$0.key] == nil }.keys))
    let manualPosition = manualPositions(for: DayKey(contextID: contextID, date: date))

    func entry(_ task: TaskItem) -> PlanEntry {
      PlanEntry(
        task: task, minutes: task.estimate ?? planning.defaultEstimateMinutes, isUnestimated: task.estimate == nil,
        reason: manualPosition[task.id] == nil ? ranking.reason(for: task) : "Your order",
        start: days[task.id]?.contains(date) == true ? startMinute(of: task.id, on: date) : nil,
        blocks: blocksByTask[task.id] ?? [],
        unplaced: unplacedEntries(of: task, on: date, blocks: blocksByTask[task.id]))
    }
    func suggested(_ lhs: TaskItem, before rhs: TaskItem) -> Bool {
      ranking.key(lhs, manual: manualPosition[lhs.id]) < ranking.key(rhs, manual: manualPosition[rhs.id])
    }

    let isPlanned: (TaskItem) -> Bool = {
      days[$0.id]?.contains(date) == true || (blocksByTask[$0.id] != nil && self.delegations[$0.id] == nil)
    }
    let entries = contextState.openTasks.filter(isPlanned).sorted(by: suggested).map(entry)
    let actionable = Set(contextState.nextActions.map(\.id))
    let inProject = filter.projectID.map(subtree(of:))
    let candidates = contextState.openTasks.filter { task in
      let isWaiting = delegations[task.id].map { !$0.isFollowUpDue(on: today) } ?? false
      let isLeftOver = days[task.id]?.first.map { $0 < today } ?? false
      let isClarified = task.isClarified || dueDates[task.id].map { $0.date <= date } ?? false
      return isClarified && task.priority != .someday
        && !isPlanned(task)
        && (task.parentID == nil || actionable.contains(task.id)) && !isWaiting && !isLeftOver
        && matches(task, filter, today: today, inProject: inProject)
    }.sorted(by: suggested).map(entry)

    return DayPlan(
      contextID: contextID, date: date, entries: entries, candidates: candidates,
      dayStart: planning.dayStart, blocks: blocks(in: contextID, on: date),
      events: dayEvents(in: contextID, on: date),
      allDayEvents: importedEvents(in: contextID, on: date).filter(\.isAllDay),
      done: doneTasks(
        in: contextState, on: date, defaultEstimate: planning.defaultEstimateMinutes, blocks: blocksByTask),
      doneItems: doneItems(in: contextState, on: date, blocks: blocksByTask))
  }

  /// The tasks done on the day, each once: the ones completed on it or with a place on it, in the order they were
  /// finished, then the open ones with a ticked block on it.
  private func doneItems(
    in contextState: ContextState, on date: CalendarDate, blocks: [TaskID: [DayBlock]]
  ) -> [TaskItem] {
    let completed = contextState.completedTasks.filter { !$0.isDropped }.filter {
      $0.completedOn == date || blocks[$0.item.id] != nil
        || reviewRecords.plannedDays[$0.item.id] == date
          && taskStarts[$0.item.id]?.date == date
    }.map(\.item)
    let ticked = contextState.openTasks.filter { task in blocks[task.id]?.contains(where: \.isDone) == true }
    return completed + ticked
  }

  /// How many of the task's entries are unticked, dated the day and have no block: each is a stretch on the day.
  private func unplacedEntries(of task: TaskItem, on date: CalendarDate, blocks: [DayBlock]?) -> Int {
    let blocked = Set((blocks ?? []).compactMap(\.entryID))
    return task.entries.filter { $0.date == date && $0.isDone != true && !blocked.contains($0.id) }.count
  }

  private func effectiveDueDates(in contextState: ContextState) -> [TaskID: DueDate] {
    Dictionary(
      uniqueKeysWithValues: contextState.openTasks.compactMap { task -> (TaskID, DueDate)? in
        effectiveDueDate(of: task.id).map { (task.id, $0) }
      })
  }

  private func manualPositions(for key: DayKey) -> [TaskID: Int] {
    Dictionary(
      (dayOrders[key] ?? []).enumerated().map { (position, id) in (id, position) },
      uniquingKeysWith: { first, _ in first })
  }

  /// The blocks of tasks on the day, by task.
  private func taskBlocksByTask(in contextID: ContextID, on date: CalendarDate) -> [TaskID: [DayBlock]] {
    Dictionary(grouping: taskBlocks(in: contextID, on: date), by: { $0.taskID ?? TaskID("") })
  }

  /// The tasks planned for the day that are done and had a place on it, in the order they were finished: one for
  /// each of their blocks on the day, or one for the start they were given.
  private func doneTasks(
    in contextState: ContextState, on date: CalendarDate, defaultEstimate: Int, blocks: [TaskID: [DayBlock]]
  ) -> [PlanEntry] {
    contextState.completedTasks.filter { !$0.isDropped }.map(\.item).flatMap { task -> [PlanEntry] in
      if let held = blocks[task.id] {
        return held.map {
          PlanEntry(
            task: task, minutes: $0.end - $0.start, isUnestimated: task.estimate == nil, reason: "Done", blocks: [$0])
        }
      }
      guard reviewRecords.plannedDays[task.id] == date else { return [] }
      let start = taskStarts[task.id].flatMap { $0.date == date ? $0.minute : nil }
      guard start != nil else { return [] }
      return [
        PlanEntry(
          task: task, minutes: task.estimate ?? defaultEstimate, isUnestimated: task.estimate == nil, reason: "Done",
          start: start)
      ]
    }
  }

  /// The context's delegated tasks, the longest wait first.
  public func waitingFor(in contextID: ContextID, today: CalendarDate) -> [WaitingItem] {
    let waiting = context(contextID).openTasks.enumerated().compactMap { (position, task) -> (Int, WaitingItem)? in
      guard let delegation = delegations[task.id] else { return nil }
      let item = WaitingItem(task: task, delegation: delegation, isFollowUpDue: delegation.isFollowUpDue(on: today))
      return (position, item)
    }
    return waiting.sorted { ($0.1.delegation.since, $0.0) < ($1.1.delegation.since, $1.0) }.map { $0.1 }
  }
}

/// Where a task sits in a plan; the smaller key goes first.
struct PlanKey: Comparable {
  let manual: Int
  /// Days of urgency: the priority's weight plus the days to the hard deadline, the smaller the sooner.
  let urgency: Int
  let priority: Int
  /// The minute the task is due at on its day (09:00 when it has no time), `Int.max` with no due date: of the same
  /// priority and day, the earlier time goes first.
  let dueMinute: Int
  let project: Int
  let capture: Int

  static func < (lhs: PlanKey, rhs: PlanKey) -> Bool {
    (lhs.manual, lhs.urgency, lhs.priority, lhs.dueMinute, lhs.project, lhs.capture)
      < (rhs.manual, rhs.urgency, rhs.priority, rhs.dueMinute, rhs.project, rhs.capture)
  }
}

/// What the suggested order of a context's tasks is made of.
struct PlanRanking {
  /// Where each task sits among the context's open tasks, in capture order.
  let captureIndex: [TaskID: Int]
  /// Where each task filed in a project sits in a walk through the context's projects, depth first.
  let projectIndex: [TaskID: Int]
  let projectTitles: [TaskID: String]
  /// The due date of each task that has one, hard deadline or target date.
  let dueDates: [TaskID: DueDate]
  /// Tasks planned for another day than the plan's: they rank after all the others.
  let elsewhere: Set<TaskID>
  /// The day the plan is for.
  let day: CalendarDate

  /// Days a task with no hard deadline counts as being from one.
  static let horizonDays = 30
  /// Days a hard deadline is capped at, so a task with a far-off one ranks below one with none.
  static let farDays = 90
  /// Added to the urgency of a task planned for another day, so it comes after every other task.
  static let elsewhereOffset = 10_000

  init(_ context: ContextState, dueDates: [TaskID: DueDate], on day: CalendarDate, elsewhere: Set<TaskID> = []) {
    self.dueDates = dueDates
    self.elsewhere = elsewhere
    self.day = day
    let captured = context.openTasks.enumerated().map { (position, task) in (task.id, position) }
    captureIndex = Dictionary(captured, uniquingKeysWith: { first, _ in first })
    projectTitles = Dictionary(context.projects.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
    var index: [TaskID: Int] = [:]
    func visit(_ project: Project) {
      for child in project.children {
        switch child {
        case .task(let task):
          let position = index.count
          index[task.id] = position
        case .project(let projectID):
          if let nested = context.projects.first(where: { $0.id == projectID }) { visit(nested) }
        }
      }
    }
    context.topLevelProjects.forEach(visit)
    projectIndex = index
  }

  /// The place of a task in a plan: the user's own position first, then urgency, priority, the time it is due at,
  /// project order, capture order.
  func key(_ task: TaskItem, manual: Int?) -> PlanKey {
    PlanKey(
      manual: manual ?? Int.max, urgency: urgency(of: task), priority: Self.rank(of: task.priority),
      dueMinute: dueDates[task.id]?.timeOfDay ?? Int.max,
      project: projectIndex[task.id] ?? Int.max,
      capture: captureIndex[task.id] ?? Int.max)
  }

  /// The weight of the priority (A 0, B 10, C 20, none 30 days) plus the days left to the due date, at
  /// most the far limit, and none counting as the horizon. Overdue counts below zero, so it comes first.
  /// Someday tasks come last.
  private func urgency(of task: TaskItem) -> Int {
    let weight: Int
    switch task.priority {
    case .critical?: weight = 0
    case .important?: weight = 10
    case .optional?: weight = 20
    case nil: weight = Self.horizonDays
    case .someday?: return Int.max
    }
    let daysLeft = dueDates[task.id].map { $0.date.daysSinceEpoch - day.daysSinceEpoch } ?? Self.horizonDays
    if elsewhere.contains(task.id) { return Self.elsewhereOffset + weight + min(daysLeft, Self.farDays) }
    return weight + min(daysLeft, Self.farDays)
  }

  func reason(for task: TaskItem) -> String {
    let priority: String =
      switch task.priority {
      case .critical?: "A priority"
      case .important?: "B priority"
      case .optional?: "C priority"
      case .someday?: "Someday"
      case nil: "No priority"
      }
    var reason = priority
    if let parentID = task.parentID, let title = projectTitles[parentID] { reason += ", in project \(title)" }
    if let due = dueDates[task.id] { reason += ", due \(due.date.isoString)" }
    return reason
  }

  private static func rank(of priority: Priority?) -> Int {
    switch priority {
    case .critical?: 0
    case .important?: 1
    case .optional?: 2
    case nil: 3
    case .someday?: 4
    }
  }
}
