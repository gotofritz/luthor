import LuthorDomain

/// Builds a `ContextDeleted` envelope with short, readable defaults.
public func contextDeleted(
  _ context: String,
  id: String? = nil,
  device: String = "mac",
  lamport: UInt64 = 3
) -> EventEnvelope {
  EventEnvelope(
    id: EventID(id ?? "delete-context-\(context)"),
    deviceID: DeviceID(device),
    lamport: lamport,
    payload: .contextDeleted(ContextDeleted(contextID: ContextID(context)))
  )
}
