// No longer written: a split makes a steps task now (see `Commands.splitIntoSteps`). Kept, with its replay, so a log
// that holds it opens, and read by `Commands.migrateOldData`; it goes with the migration, after Compact Log.

/// Records that `taskID` is a step split off from the task `origin`: a copy made by splitting a task.
/// Apart from this link and the title the two share nothing; the link only lets the steps
/// of one piece of work be collected, to set the estimate against the time spent. A step split off from a step
/// leads back to the first task through the links. Ignored unless both tasks exist and differ, and if it would close a loop.
public struct TaskSplitOff: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let origin: TaskID

  public init(taskID: TaskID, origin: TaskID) {
    self.taskID = taskID
    self.origin = origin
  }
}
