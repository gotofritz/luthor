import LuthorDomain

/// Builds a `TaskModeSet` envelope with short, readable defaults.
public func modeSet(
  _ task: String,
  _ mode: TaskMode,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "mode-\(task)-\(mode.rawValue)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskModeSet(TaskModeSet(taskID: TaskID(task), mode: mode))
  )
}

/// Builds an `EntrySet` envelope: an entry of a task's list.
public func entrySet(
  _ entry: String,
  task: String,
  _ text: String,
  done: Bool? = nil,
  on day: String? = nil,
  at start: Int? = nil,
  minutes: Int? = nil,
  position: Int? = nil,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 4
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "entry-\(entry)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .entrySet(
      EntrySet(
        entryID: EntryID(entry), taskID: TaskID(task), text: text, isDone: done, date: day.map(date),
        start: start, minutes: minutes, position: position))
  )
}

/// Builds an `EntryRemoved` envelope.
public func entryRemoved(
  _ entry: String,
  task: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 5
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "entry-removed-\(entry)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .entryRemoved(EntryRemoved(taskID: TaskID(task), entryID: EntryID(entry)))
  )
}

/// Builds a `CompletionDated` envelope with short, readable defaults.
public func completionDated(
  _ task: String,
  on day: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 9
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "dated-\(task)-\(day)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .completionDated(CompletionDated(taskID: TaskID(task), completedOn: date(day)))
  )
}
