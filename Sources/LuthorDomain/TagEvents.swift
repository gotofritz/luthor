/// Creates a tag in a context. Tags belong to a context, so `@calls` at work and at home are different tags.
public struct TagCreated: Equatable, Codable, Sendable {
  public let tagID: TagID
  public let name: String
  public let contextID: ContextID

  /// `contextID` is `viewID` in the log: the event format is frozen, so the name on the wire stays.
  private enum CodingKeys: String, CodingKey {
    case tagID, name
    case contextID = "viewID"
  }

  public init(tagID: TagID, name: String, contextID: ContextID) {
    self.tagID = tagID
    self.name = name
    self.contextID = contextID
  }
}

/// Puts a tag on an open task of the tag's context.
public struct TaskTagged: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let tagID: TagID

  public init(taskID: TaskID, tagID: TagID) {
    self.taskID = taskID
    self.tagID = tagID
  }
}

/// Takes a tag off a task.
public struct TaskUntagged: Equatable, Codable, Sendable {
  public let taskID: TaskID
  public let tagID: TagID

  public init(taskID: TaskID, tagID: TagID) {
    self.taskID = taskID
    self.tagID = tagID
  }
}

/// Deletes a tag, and takes it off every task that carries it. Ignored for a tag that does not exist.
public struct TagDeleted: Equatable, Codable, Sendable {
  public let tagID: TagID

  public init(tagID: TagID) {
    self.tagID = tagID
  }
}
