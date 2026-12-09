import LuthorDomain

/// Builds a `CalendarEventImported` envelope: an event of a source calendar, timed (minutes after midnight) or, with
/// no minutes, lasting whole days from `day` to `endDay`.
public func calendarEventImported(
  _ uid: String,
  _ title: String,
  on day: String,
  from startMinute: Int? = nil,
  to endMinute: Int? = nil,
  endDay: String? = nil,
  occurrence: String? = nil,
  calendar: String = "cal",
  context: String = "default",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 2
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "cal-\(calendar)-\(uid)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .calendarEventImported(
      CalendarEventImported(
        calendarID: calendar, uid: uid, occurrence: occurrence, contextID: ContextID(context), title: title,
        start: date(day), startMinute: startMinute, end: date(endDay ?? day), endMinute: endMinute)))
}

/// Builds a `CalendarEventRemoved` envelope.
public func calendarEventRemoved(
  _ uid: String,
  occurrence: String? = nil,
  calendar: String = "cal",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "cal-removed-\(calendar)-\(uid)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .calendarEventRemoved(CalendarEventRemoved(calendarID: calendar, uid: uid, occurrence: occurrence)))
}

/// Builds a `CalendarEventMatched` envelope: the imported event `uid` of `calendar` is matched to `task`.
public func calendarEventMatched(
  _ uid: String,
  to task: String,
  occurrence: String? = nil,
  calendar: String = "cal",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 4
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "cal-matched-\(calendar)-\(uid)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .calendarEventMatched(
      CalendarEventMatched(calendarID: calendar, uid: uid, occurrence: occurrence, taskID: TaskID(task))))
}

/// Builds a `CalendarEventUnmatched` envelope.
public func calendarEventUnmatched(
  _ uid: String,
  occurrence: String? = nil,
  calendar: String = "cal",
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 5
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "cal-unmatched-\(calendar)-\(uid)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .calendarEventUnmatched(CalendarEventUnmatched(calendarID: calendar, uid: uid, occurrence: occurrence)))
}
