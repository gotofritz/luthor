/// What a task is: one piece of work done once (standalone), or one made of entries (multiple): done in parts, or many
/// times. The mode says what the entries of the task mean; it never changes them. The log of older builds says
/// `steps` or `series` for a multiple task, and both still read as multiple; `multiple` is what is written.
public enum TaskMode: String, Codable, Sendable {
  public init(from decoder: any Decoder) throws {
    let raw = try decoder.singleValueContainer().decode(String.self)
    switch raw {
    case "standalone": self = .standalone
    case "multiple", "steps", "series": self = .multiple
    default: throw UnknownValueError(value: raw)
    }
  }

  case standalone
  case multiple
}

/// One line of a task's list: text and, optionally, a tick (`isDone`, `nil` when the line has none), a day and the
/// minutes spent. A line with none of these is plain information.
public struct TaskEntry: Equatable, Codable, Sendable {
  public let id: EntryID
  public let text: String
  /// Whether the entry is ticked; `nil` for an entry with no tick box.
  public let isDone: Bool?
  public let date: CalendarDate?
  /// When it started, in minutes after midnight on its day; `nil` for none.
  public let start: Int?
  public let minutes: Int?

  public init(
    id: EntryID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil, start: Int? = nil,
    minutes: Int? = nil
  ) {
    self.id = id
    self.text = text
    self.isDone = isDone
    self.date = date
    self.start = start
    self.minutes = minutes
  }
}

/// Gives a task a mode. The entries it has stay as they are.
public struct TaskModeSet: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let mode: TaskMode

  public init(taskID: TaskID, mode: TaskMode) {
    self.taskID = taskID
    self.mode = mode
  }
}

/// Adds an entry to a task's list, or changes the one with this ID to what this says (all of it: a tick, day,
/// start or minutes left out are cleared). A new entry goes at `position` in the list, or last; an entry that is there
/// keeps its place. Two Macs adding entries at once each keep theirs, as every entry has an ID of its own.
public struct EntrySet: Equatable, Codable, Sendable {
  public let entryID: EntryID
  public let taskID: TaskID
  public let text: String
  public let isDone: Bool?
  public let date: CalendarDate?
  /// When it started, in minutes after midnight on its day; left out for none. An entry from a block has the
  /// block's start, and one with no block the time it was ticked.
  public let start: Int?
  public let minutes: Int?
  /// Where a new entry goes among the others; `nil` for last.
  public let position: Int?

  public init(
    entryID: EntryID, taskID: TaskID, text: String, isDone: Bool? = nil, date: CalendarDate? = nil,
    start: Int? = nil, minutes: Int? = nil, position: Int? = nil
  ) {
    self.entryID = entryID
    self.taskID = taskID
    self.text = text
    self.isDone = isDone
    self.date = date
    self.start = start
    self.minutes = minutes
    self.position = position
  }
}

/// Takes an entry off a task's list.
public struct EntryRemoved: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let entryID: EntryID

  public init(taskID: TaskID, entryID: EntryID) {
    self.taskID = taskID
    self.entryID = entryID
  }
}
