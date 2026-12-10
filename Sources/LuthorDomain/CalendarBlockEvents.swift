/// Puts a block on a context's day, or changes the one with this ID: a stretch of the day (start and end, minutes
/// after midnight) that points at a task, or at none. A block with a `taskID` is time spent on that task, and puts
/// the task on the day; a task can have several blocks on a day and blocks on several days. A block with no
/// task is an untracked block (lunch, a meeting) and carries its own `title`. Setting a block again keeps whether it
/// is ticked.
public struct BlockSet: Equatable, Codable, Sendable {
  public let blockID: BlockID
  public let contextID: ContextID
  public let date: CalendarDate
  public let start: Int
  public let end: Int
  /// The task the block is for; `nil` for an untracked block.
  public let taskID: TaskID?
  /// What an untracked block is called; a block of a task shows the task's title.
  public let title: String?

  public init(
    blockID: BlockID, contextID: ContextID, date: CalendarDate, start: Int, end: Int, taskID: TaskID?, title: String?
  ) {
    self.blockID = blockID
    self.contextID = contextID
    self.date = date
    self.start = start
    self.end = end
    self.taskID = taskID
    self.title = title
  }
}

/// Takes a block off its day.
public struct BlockRemoved: Equatable, Codable, Sendable {
  public let blockID: BlockID

  public init(blockID: BlockID) {
    self.blockID = blockID
  }
}

/// Ticks a block as done, or unticks it. A ticked block is locked in its place on the day.
public struct BlockTicked: Equatable, Codable, Sendable {
  public let blockID: BlockID
  public let isDone: Bool

  public init(blockID: BlockID, isDone: Bool) {
    self.blockID = blockID
    self.isDone = isDone
  }
}
