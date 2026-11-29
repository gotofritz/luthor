import LuthorDomain

/// Builds a `TipSet` envelope with short, readable defaults.
public func tipSet(
  _ tip: String,
  _ text: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 1
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "set-tip-\(tip)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .tipSet(TipSet(tipID: TipID(tip), text: text))
  )
}

/// Builds a `TipRemoved` envelope with short, readable defaults.
public func tipRemoved(
  _ tip: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 9
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "remove-tip-\(tip)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .tipRemoved(TipRemoved(tipID: TipID(tip)))
  )
}

/// Builds a `TipShown` envelope with short, readable defaults.
public func tipShown(
  _ tip: String,
  on day: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 5
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "show-tip-\(tip)-\(day)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .tipShown(TipShown(tipID: TipID(tip), day: date(day)))
  )
}

/// Builds a `TipsRewound` envelope with short, readable defaults.
public func tipsRewound(
  keeping tip: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 6
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "rewind-tips-\(tip)-\(lamport)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .tipsRewound(TipsRewound(keeping: TipID(tip)))
  )
}
