import LuthorDomain

/// What sits next to a task or block of untracked time on the day's calendar, in time order: the end of what comes
/// before it and the start of what comes after it, `nil` where nothing does. For the Previous Task and Next Task
/// buttons of the times form.
public struct DayNeighbours: Equatable, Sendable {
  public var previousEnd: Int?
  public var nextStart: Int?

  public init(previousEnd: Int?, nextStart: Int?) {
    self.previousEnd = previousEnd
    self.nextStart = nextStart
  }
}

extension LibraryViewModel {
  /// The neighbours of a planned task on the day shown.
  public func neighbours(ofTask taskID: TaskID) -> DayNeighbours {
    neighbours(of: taskID.rawValue)
  }

  /// The neighbours of a block of untracked time on the day shown.
  public func neighbours(ofBlock blockID: BlockID) -> DayNeighbours {
    neighbours(of: blockID.rawValue)
  }

  /// Everything on the calendar of the day shown, the tasks done and the blocks included, from the earliest.
  private func neighbours(of id: String) -> DayNeighbours {
    let spans =
      (planSlots + planDone).map { (id: $0.entry.task.id.rawValue, start: $0.start, end: $0.end) }
      + planBlocks.map { (id: $0.id.rawValue, start: $0.start, end: $0.end) }
    let sorted = spans.sorted { $0.start < $1.start }
    guard let position = sorted.firstIndex(where: { $0.id == id }) else {
      return DayNeighbours(previousEnd: nil, nextStart: nil)
    }
    return DayNeighbours(
      previousEnd: position > sorted.startIndex ? sorted[position - 1].end : nil,
      nextStart: position + 1 < sorted.endIndex ? sorted[position + 1].start : nil)
  }
}
