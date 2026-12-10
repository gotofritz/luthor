/// Identifies one event in the log. Unique across all devices.
public struct EventID: Hashable, Comparable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  public static func < (lhs: EventID, rhs: EventID) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

/// Identifies the device that wrote an event.
public struct DeviceID: Hashable, Comparable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  public static func < (lhs: DeviceID, rhs: DeviceID) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

/// Identifies an item: a task, or a project, which is a task that holds others.
public struct TaskID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  /// The ID of the task that repeats `previous`, worked out from it so that two devices completing the same
  /// task write the same next one. It is a fixed-length hash, so a long series of tasks does not grow the IDs.
  public static func recurring(after previous: TaskID) -> TaskID {
    TaskID("r" + hash(previous.rawValue))
  }

  /// The ID of the copy of `source` that is made when the item `copy` is made out of the item that holds
  /// `source`, worked out from both so that two devices make the same one.
  public static func copied(_ source: TaskID, under copy: TaskID) -> TaskID {
    TaskID("c" + hash(copy.rawValue + "/" + source.rawValue))
  }

  private static func hash(_ text: String) -> String {
    var low: UInt64 = 0xcbf2_9ce4_8422_2325
    var high: UInt64 = 0x8422_2325_cbf2_9ce4
    for byte in text.utf8 {
      low = (low ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
      high = (high &+ UInt64(byte)) &* 0x0000_0100_0000_01b3 ^ (high >> 29)
    }
    return hex(high) + hex(low)
  }

  private static func hex(_ value: UInt64) -> String {
    let digits = String(value, radix: 16)
    return String(repeating: "0", count: 16 - digits.count) + digits
  }
}

/// Identifies a tag, a label such as `@calls` that belongs to one context.
public struct TagID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }
}

/// Identifies a block of untracked time on a day, such as lunch.
public struct BlockID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }
}

/// Identifies an entry of a task's list: a step, a line of history or a piece of information.
public struct EntryID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  /// The ID of the copy of `source` that is made when the item `copy` is made out of the item that holds
  /// `source`, worked out from both so that two devices make the same one.
  public static func copied(_ source: EntryID, under copy: TaskID) -> EntryID {
    EntryID("e" + TaskID.copied(TaskID(source.rawValue), under: copy).rawValue.dropFirst())
  }
}

/// Identifies a session: a stretch of a task's day set apart from the rest of it, for a task done on and off.
public struct SessionID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }
}

/// Identifies a context, a separate space such as Work or Private that every task and project belongs to.
public struct ContextID: Hashable, Codable, Sendable {
  /// The context replay always creates; it holds everything written before contexts existed.
  public static let `default` = ContextID("default")

  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }
}

extension EventID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension DeviceID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension TaskID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension ContextID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension BlockID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension EntryID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension SessionID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

extension TagID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

/// Identifies a tip, a line of text the header shows one day at a time.
public struct TipID: Hashable, Codable, Sendable {
  public let rawValue: String

  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  /// The tip a library starts with, which says that tips exist and where to change them.
  public static let welcome = TipID("welcome")
}

extension TipID {
  public init(from decoder: any Decoder) throws {
    self.init(try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}
