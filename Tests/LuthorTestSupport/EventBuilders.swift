import LuthorDomain

/// Builds a `TaskCaptured` envelope with short, readable defaults; `parent` files the task in an item.
public func captured(
  _ task: String,
  _ title: String,
  id: String? = nil,
  context: String = "default",
  on day: String? = nil,
  under parent: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 1
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "capture-\(task)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskCaptured(
      TaskCaptured(
        taskID: TaskID(task), title: title, contextID: ContextID(context), createdOn: day.map(date),
        parentID: parent.map(TaskID.init)))
  )
}

/// Builds a `TaskCompleted` envelope with short, readable defaults.
public func completed(
  _ task: String,
  id: String? = nil,
  device: String = "mac",
  on day: String? = nil,
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "complete-\(task)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskCompleted(TaskCompleted(taskID: TaskID(task), completedOn: day.map(date)))
  )
}

/// Builds the `TaskCaptured` envelope that creates a project, with short, readable defaults.
public func projectCreated(
  _ project: String,
  _ title: String,
  kind: ProjectKind = .parallel,
  under parent: String? = nil,
  id: String? = nil,
  context: String = "default",
  on day: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 1
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "create-\(project)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskCaptured(
      TaskCaptured(
        taskID: TaskID(project), title: title, contextID: ContextID(context), createdOn: day.map(date),
        parentID: parent.map(TaskID.init), kind: kind))
  )
}

/// Builds a `TaskMoved` envelope that nests a project, with short, readable defaults; a `nil` parent un-nests.
public func nested(
  _ project: String,
  under parent: String?,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "nest-\(project)-\(parent ?? "top")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskMoved(TaskMoved(taskID: TaskID(project), parentID: parent.map(TaskID.init)))
  )
}

/// Builds a `TaskMoved` envelope that files a task into a project, with short, readable defaults.
public func moved(
  _ task: String,
  to project: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "move-\(task)-\(project)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskMoved(TaskMoved(taskID: TaskID(task), parentID: TaskID(project)))
  )
}

/// Builds the `TaskCompleted` envelope that completes a project, with short, readable defaults.
public func projectCompleted(
  _ project: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "complete-\(project)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskCompleted(TaskCompleted(taskID: TaskID(project)))
  )
}

/// Builds a `ContextCreated` envelope with short, readable defaults.
public func contextCreated(
  _ context: String,
  _ name: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 1
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "create-context-\(context)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .contextCreated(ContextCreated(contextID: ContextID(context), name: name))
  )
}

/// Builds a `ContextRenamed` envelope with short, readable defaults.
public func contextRenamed(
  _ context: String,
  to name: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "rename-context-\(context)-\(name)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .contextRenamed(ContextRenamed(contextID: ContextID(context), name: name))
  )
}

/// Builds a `TaskMovedToContext` envelope with short, readable defaults.
public func movedToContext(
  _ task: String,
  toContext context: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "move-\(task)-context-\(context)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskMovedToContext(TaskMovedToContext(taskID: TaskID(task), contextID: ContextID(context)))
  )
}

/// Builds the `TaskMovedToContext` envelope that takes a project across, with short, readable defaults.
public func projectMovedToContext(
  _ project: String,
  toContext context: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "move-\(project)-context-\(context)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskMovedToContext(TaskMovedToContext(taskID: TaskID(project), contextID: ContextID(context)))
  )
}

/// Builds a `TaskPrioritized` envelope with short, readable defaults; a `nil` priority clears it.
public func prioritized(
  _ task: String,
  as priority: Priority?,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "prioritize-\(task)-\(priority?.rawValue ?? "none")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskPrioritized(TaskPrioritized(taskID: TaskID(task), priority: priority))
  )
}

/// Builds a `TaskEstimated` envelope with short, readable defaults; a `nil` estimate clears it.
public func estimated(
  _ task: String,
  as minutes: Int?,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "estimate-\(task)-\(minutes.map(String.init) ?? "none")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskEstimated(TaskEstimated(taskID: TaskID(task), minutes: minutes))
  )
}

public func item(
  _ task: String,
  _ title: String,
  in project: String? = nil,
  context: String = "default",
  priority: Priority? = nil,
  estimate: Int? = nil,
  notes: String? = nil,
  createdOn day: String? = nil
) -> TaskItem {
  TaskItem(
    id: TaskID(task), title: title, contextID: ContextID(context), parentID: project.map(TaskID.init),
    priority: priority, estimate: estimate, notes: notes, createdOn: day.map(date))
}

/// A project as replay lists it. `tasks` are its children; `children` replaces them where sub-projects
/// are mixed in.
public func project(
  _ project: String,
  _ title: String,
  kind: ProjectKind = .parallel,
  context: String = "default",
  under parent: String? = nil,
  tasks: [TaskItem] = [],
  children: [ProjectChild]? = nil,
  notes: String? = nil,
  createdOn day: String? = nil
) -> Project {
  Project(
    id: TaskID(project), title: title, kind: kind, contextID: ContextID(context), parentID: parent.map(TaskID.init),
    children: children ?? tasks.map(ProjectChild.task), notes: notes, createdOn: day.map(date))
}

/// A sub-project as a child of its parent.
public func sub(_ project: String) -> ProjectChild {
  .project(TaskID(project))
}

/// Builds a `SettingChanged` envelope with short, readable defaults; a `nil` value clears it, and a
/// `nil` context makes it global.
public func settingChanged(
  _ key: SettingKey,
  to value: String?,
  context: String? = nil,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 1
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "setting-\(key.rawValue)-\(context ?? "global")-\(value ?? "clear")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .settingChanged(SettingChanged(key: key, value: value, contextID: context.map(ContextID.init)))
  )
}

/// A `CalendarDate` from `"2026-10-19"`; stops the test run on a string that is not a date.
public func date(_ iso: String) -> CalendarDate {
  guard let parsed = CalendarDate(isoString: iso) else { fatalError("not a calendar date: \(iso)") }
  return parsed
}

/// An old log's `TaskScheduled`: it plans nothing now, and is only remembered for the day a task completed later was
/// planned for.
public func legacyScheduled(_ task: String, on day: String, id: String? = nil, lamport: UInt64 = 2) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "legacy-schedule-\(task)-\(day)"), deviceID: DeviceID("mac"), lamport: lamport,
    payload: .taskScheduled(TaskScheduled(taskID: TaskID(task), date: date(day))))
}

/// Plans a task for a day the way the app does: a dash entry dated that day (the entry `plan-<task>`, so planning it
/// again moves the plan, as it did when a task had one planned day).
public func scheduled(
  _ task: String,
  on day: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "schedule-\(task)-\(day)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .entrySet(
      EntrySet(entryID: EntryID("plan-\(task)"), taskID: TaskID(task), text: "-", isDone: false, date: date(day)))
  )
}

/// Takes the task off the day `scheduled` put it on: the entry `plan-<task>` goes.
public func unscheduled(
  _ task: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "unschedule-\(task)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .entryRemoved(EntryRemoved(taskID: TaskID(task), entryID: EntryID("plan-\(task)")))
  )
}

/// Builds a `DayPlanOrdered` envelope with short, readable defaults.
public func planOrdered(
  _ tasks: [String],
  on day: String,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "order-\(context)-\(day)-\(tasks.joined(separator: ","))"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .dayPlanOrdered(
      DayPlanOrdered(contextID: ContextID(context), date: date(day), taskIDs: tasks.map(TaskID.init)))
  )
}

/// Builds a `DayCapacitySet` envelope with short, readable defaults; `nil` minutes clears it.
public func dayCapacitySet(
  _ minutes: Int?,
  on day: String,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "capacity-\(context)-\(day)-\(minutes.map(String.init) ?? "clear")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .dayCapacitySet(DayCapacitySet(contextID: ContextID(context), date: date(day), minutes: minutes))
  )
}

/// Builds a `TaskDelegated` envelope with short, readable defaults.
public func delegated(
  _ task: String,
  to name: String,
  since: String = "2026-10-19",
  followUp: String? = nil,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "delegate-\(task)-\(name)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskDelegated(
      TaskDelegated(taskID: TaskID(task), to: name, since: date(since), followUpDate: followUp.map(date)))
  )
}

/// Builds a `TaskReclaimed` envelope with short, readable defaults.
public func reclaimed(
  _ task: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 4
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "reclaim-\(task)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskReclaimed(TaskReclaimed(taskID: TaskID(task)))
  )
}

/// Builds a `TaskDropped` envelope with short, readable defaults.
public func dropped(
  _ task: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "drop-\(task)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskDropped(TaskDropped(taskID: TaskID(task)))
  )
}
