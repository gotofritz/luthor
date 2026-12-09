import LuthorDomain

/// Builds a `TaskDueSet` envelope with short, readable defaults; a `nil` day clears the due date, and a `nil`
/// minute leaves it with no time of day.
public func dueSet(
  _ task: String,
  on day: String?,
  hard: Bool = true,
  minute: Int? = nil,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "due-\(task)-\(day ?? "none")-\(hard ? "hard" : "target")\(minute.map { "-\($0)" } ?? "")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskDueSet(
      TaskDueSet(
        taskID: TaskID(task), date: day.map(date), isHard: day != nil && hard, minute: day == nil ? nil : minute))
  )
}

/// Builds a `TaskDeferUntilSet` envelope; a `nil` day clears the start date.
public func deferUntilSet(
  _ task: String,
  on day: String?,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "defer-\(task)-\(day ?? "none")"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .taskDeferUntilSet(TaskDeferUntilSet(taskID: TaskID(task), date: day.map(date)))
  )
}
