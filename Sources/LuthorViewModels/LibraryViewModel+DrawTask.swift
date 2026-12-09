import LuthorDomain

/// The span drawn on the day's hour grid, in minutes after midnight, and whether it is free.
public struct DrawnSpan: Equatable, Sendable {
  public let start: Int
  public let end: Int
  /// Whether nothing planned, done, blocked off or imported stands in the span, so a task can be made there.
  public let isFree: Bool
}

extension LibraryViewModel {
  /// How finely a drawn span is cut: five minutes, the shortest estimate there is.
  private static let drawnStep = 5

  /// The span between two points of the grid as drawn, with the shorter end first: both ends snap to the nearest
  /// five minutes and the span stops at the end of the day. `nil` for a span too short to hold a task, as a click
  /// makes.
  public func drawnSpan(between first: Int, and second: Int) -> DrawnSpan? {
    let step = Self.drawnStep
    let start = (max(min(first, second), 0) + step / 2) / step * step
    let end = min((max(first, second) + step / 2) / step * step, dayLimit)
    guard end - start >= step else { return nil }
    let taken =
      planSlots.map { ($0.start, $0.end) } + planDone.map { ($0.start, $0.end) }
      + planBlocks.map { ($0.start, $0.end) } + planEvents.map { ($0.start, $0.end) }
    let clashes = taken.contains { $0.0 < end && $0.1 > start }
    return DrawnSpan(start: start, end: end, isFree: !clashes)
  }

  /// Starts a new task for the span drawn between two points of the day shown: planned for that day, starting at
  /// the span's start and as long as the span. Nothing is made when the span is too short or any task, done task,
  /// block of untracked time or imported event is in it. A task begun before is dropped. Nothing is written before OK.
  @discardableResult
  public func addTaskDrawn(between first: Int, and second: Int) -> Bool {
    guard let span = drawnSpan(between: first, and: second), span.isFree else { return false }
    addTaskOnShownDay()
    newItem?.card.estimate = span.end - span.start
    newItem?.estimateEdited = true
    newItem?.startMinute = span.start
    return true
  }
}
