import LuthorDomain

/// Builds a `TaskStartSet` envelope in minutes after midnight; `nil` clears the start.
public func startSet(
  _ task: String,
  _ minute: Int?,
  on day: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "start-\(task)-\(day)-\(minute.map(String.init) ?? "clear")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskStartSet(TaskStartSet(taskID: TaskID(task), date: date(day), minute: minute))
  )
}

/// Builds a `DayHoursSet` envelope in minutes after midnight; `nil` clears the day's own hours.
public func dayHoursSet(
  _ start: Int?,
  _ end: Int?,
  on day: String,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "hours-\(context)-\(day)-\(start.map(String.init) ?? "clear")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .dayHoursSet(DayHoursSet(contextID: ContextID(context), date: date(day), start: start, end: end))
  )
}

/// Builds a `BlockSet` envelope for a block of untracked time, in minutes after midnight.
public func blockSet(
  _ block: String,
  _ title: String,
  _ start: Int,
  _ end: Int,
  on day: String,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "block-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockSet(
      BlockSet(
        blockID: BlockID(block), contextID: ContextID(context), date: date(day), start: start, end: end, taskID: nil,
        title: title))
  )
}

/// Builds a `BlockRemoved` envelope.
public func blockRemoved(_ block: String, id: String? = nil, device: String = "mac", lamport: UInt64 = 3)
  -> EventEnvelope
{
  EventEnvelope(
    id: EventID(id ?? "block-removed-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockRemoved(BlockRemoved(blockID: BlockID(block)))
  )
}

/// Builds a `BlockSet` envelope for a block of a task: a stretch of the task's day, in minutes after midnight.
public func taskBlockSet(
  _ block: String,
  task: String,
  _ start: Int,
  _ end: Int,
  on day: String,
  entry: String? = nil,
  sizedByHand: Bool? = nil,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 4
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "task-block-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockSet(
      BlockSet(
        blockID: BlockID(block), contextID: ContextID(context), date: date(day), start: start, end: end,
        taskID: TaskID(task), title: nil, entryID: entry.map { EntryID($0) },
        sizedByHand: sizedByHand))
  )
}

/// Builds a `BlockSet` envelope for an untracked block: a stretch of a day that points at no task.
public func untrackedBlockSet(
  _ block: String,
  _ title: String,
  _ start: Int,
  _ end: Int,
  on day: String,
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "untracked-block-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockSet(
      BlockSet(
        blockID: BlockID(block), contextID: ContextID(context), date: date(day), start: start, end: end, taskID: nil,
        title: title))
  )
}

/// Builds a `BlockRemoved` envelope.
public func blockDeleted(_ block: String, id: String? = nil, device: String = "mac", lamport: UInt64 = 5)
  -> EventEnvelope
{
  EventEnvelope(
    id: EventID(id ?? "block-deleted-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockRemoved(BlockRemoved(blockID: BlockID(block)))
  )
}

/// Builds a `BlockTicked` envelope.
public func blockTicked(
  _ block: String, done: Bool = true, id: String? = nil, device: String = "mac", lamport: UInt64 = 6
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "block-ticked-\(block)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .blockTicked(BlockTicked(blockID: BlockID(block), isDone: done))
  )
}
