/// Puts a block on a context's day, or changes the one with this ID: a stretch of the day (start and end, minutes
/// after midnight) that points at a task, or at none. A block with a `taskID` is time spent on that task, and puts
/// the task on the day; a task can have several blocks on a day and blocks on several days. A block with no
/// task is an untracked block (lunch, a meeting) and carries its own `title`. A block of a task in steps mode or a
/// series may point at one entry of the task, its `entryID`: the step or occurrence it is time for. Setting a block
/// again keeps whether it is ticked. A block whose length was set by hand says so (`sizedByHand`), so a change of the
/// task's estimate leaves its length alone.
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
  /// The entry of the task the block is for, if any; left out for none.
  public let entryID: EntryID?
  /// `true` when the block's length was set by hand, so the task's estimate no longer sets it; left out otherwise.
  public let sizedByHand: Bool?

  public init(
    blockID: BlockID, contextID: ContextID, date: CalendarDate, start: Int, end: Int, taskID: TaskID?, title: String?,
    entryID: EntryID? = nil, sizedByHand: Bool? = nil
  ) {
    self.blockID = blockID
    self.contextID = contextID
    self.date = date
    self.start = start
    self.end = end
    self.taskID = taskID
    self.title = title
    self.entryID = entryID
    self.sizedByHand = sizedByHand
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
