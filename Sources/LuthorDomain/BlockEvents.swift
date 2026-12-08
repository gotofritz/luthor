/// Puts a block of untracked time on one context's day, or changes the one with this ID: a lunch, a shopping
/// trip. Times are minutes after midnight. Tasks flow round it.
public struct DayBlockSet: Equatable, Codable, Sendable {
  public let blockID: BlockID
  public let contextID: ContextID
  public let date: CalendarDate
  public let title: String
  public let start: Int
  public let end: Int

  /// `contextID` is `viewID` in the log: the event format is frozen, so the name on the wire stays.
  private enum CodingKeys: String, CodingKey {
    case blockID, date, title, start, end
    case contextID = "viewID"
  }

  public init(blockID: BlockID, contextID: ContextID, date: CalendarDate, title: String, start: Int, end: Int) {
    self.blockID = blockID
    self.contextID = contextID
    self.date = date
    self.title = title
    self.start = start
    self.end = end
  }
}

/// Takes a block of untracked time off its day.
public struct DayBlockRemoved: Equatable, Codable, Sendable {
  public let blockID: BlockID

  public init(blockID: BlockID) {
    self.blockID = blockID
  }
}
