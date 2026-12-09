import LuthorDomain

/// The times of a task split in two on the day shown: the part it keeps (A) and the part cut off (B), in minutes
/// after midnight.
public struct SplitTimes: Equatable, Sendable {
  public var aStart: Int
  public var aEnd: Int
  public var bStart: Int
  public var bEnd: Int

  public init(aStart: Int, aEnd: Int, bStart: Int, bEnd: Int) {
    self.aStart = aStart
    self.aEnd = aEnd
    self.bStart = bStart
    self.bEnd = bEnd
  }
}

/// One of the four times of a split.
public enum SplitField: Sendable {
  case aStart, aEnd, bStart, bEnd
}

/// The times of a split as they are edited. With the estimate respected, A and B together keep the estimate: a
/// new start for A moves B's end the same way, a new end for A moves B's start the same way, and A's other end
/// stays where it is. B keeps its length when one of its own times is moved. Without, a time moves alone. An end
/// is always after its start: an edit that would break that, or take a time out of the day, is refused.
public struct SplitEditor: Equatable, Sendable {
  public private(set) var times: SplitTimes
  public private(set) var respectsEstimate: Bool
  /// Whether the estimate can be respected at all: not when the part kept has already used it up.
  public let canRespectEstimate: Bool
  /// The minutes after midnight the day ends at; no time may go past it.
  public let limit: Int

  public init(times: SplitTimes, respectsEstimate: Bool, canRespectEstimate: Bool, limit: Int) {
    self.times = times
    self.canRespectEstimate = canRespectEstimate
    self.respectsEstimate = respectsEstimate && canRespectEstimate
    self.limit = limit
  }

  /// The time of a field, in minutes after midnight.
  public func time(_ field: SplitField) -> Int {
    times[keyPath: Self.path(of: field)]
  }

  /// Switches respecting the estimate on or off; on is ignored when it cannot be respected.
  public mutating func setRespectsEstimate(_ respects: Bool) {
    respectsEstimate = respects && canRespectEstimate
  }

  /// Sets a time to `minute`. Returns whether it was taken; a refused edit changes nothing.
  @discardableResult
  public mutating func set(_ field: SplitField, to minute: Int) -> Bool {
    var edited = times
    let moved = minute - time(field)
    if respectsEstimate {
      switch field {
      case .aStart:
        edited.aStart = minute
        edited.bEnd += moved
      case .aEnd:
        edited.aEnd = minute
        edited.bStart += moved
      case .bStart:
        edited.bStart = minute
        edited.bEnd += moved
      case .bEnd:
        edited.bEnd = minute
        edited.bStart += moved
      }
    } else {
      edited[keyPath: Self.path(of: field)] = minute
    }
    // Only a part the edit changed has to be valid, so a part that starts out too short can be mended.
    let aChanged = edited.aStart != times.aStart || edited.aEnd != times.aEnd
    let bChanged = edited.bStart != times.bStart || edited.bEnd != times.bEnd
    let aFits = !aChanged || (edited.aEnd > edited.aStart && edited.aStart >= 0 && edited.aEnd <= limit)
    let bFits = !bChanged || (edited.bEnd > edited.bStart && edited.bStart >= 0 && edited.bEnd <= limit)
    guard aFits, bFits else { return false }
    times = edited
    return true
  }

  private static func path(of field: SplitField) -> WritableKeyPath<SplitTimes, Int> {
    switch field {
    case .aStart: \.aStart
    case .aEnd: \.aEnd
    case .bStart: \.bStart
    case .bEnd: \.bEnd
    }
  }
}

extension SplitEditor {
  /// The split a task starts with, for a task on the calendar from `start` to `end` that holds `estimate` minutes,
  /// when it is `now` on the day. A task under way keeps its start and ends now, and the part cut off starts now with
  /// what is left of the estimate (a minute if none is). One already over keeps its times, and the part cut off starts
  /// now with what the first part did not use, or a minute, with the estimate then not to be respected. One not
  /// started (or on another day) is split in halves, a minute apart.
  static func proposal(start: Int, end: Int, estimate: Int, now: Int?, limit: Int) -> SplitEditor {
    var times: SplitTimes
    var respects = true
    var can = true
    if let now, start < now {
      let spent = min(now, end) - start
      if end > now {
        let remaining = estimate - spent
        times = SplitTimes(aStart: start, aEnd: now, bStart: now, bEnd: now + (remaining > 0 ? remaining : 1))
      } else if end - start < estimate {
        times = SplitTimes(aStart: start, aEnd: end, bStart: now, bEnd: now + estimate - (end - start))
      } else {
        times = SplitTimes(aStart: start, aEnd: end, bStart: now, bEnd: now + 1)
        respects = false
        can = false
      }
    } else {
      let half = start + (end - start) / 2
      times = SplitTimes(aStart: start, aEnd: half, bStart: half + 1, bEnd: end)
      respects = end - start == estimate
    }
    return SplitEditor(times: times, respectsEstimate: respects, canRespectEstimate: can, limit: limit)
  }
}

/// Which time of a task's own block.
public enum TimesField: Sendable {
  case start, end
}

/// The start and end of a single planned task as they are edited in Edit Times. With the estimate respected, a new
/// start moves the end to keep the duration and a new end moves the start. Without, a time moves alone, but an end
/// is always after its start. An edit that breaks that, or takes a time out of the day, is refused.
public struct TimesEditor: Equatable, Sendable {
  public private(set) var start: Int
  public private(set) var end: Int
  public private(set) var respectsEstimate: Bool
  /// The minutes after midnight the day ends at; no time may go past it.
  public let limit: Int

  public init(start: Int, end: Int, respectsEstimate: Bool, limit: Int) {
    self.start = start
    self.end = end
    self.respectsEstimate = respectsEstimate
    self.limit = limit
  }

  public func time(_ field: TimesField) -> Int {
    field == .start ? start : end
  }

  public mutating func setRespectsEstimate(_ respects: Bool) {
    respectsEstimate = respects
  }

  /// Sets a time to `minute`. Returns whether it was taken; a refused edit changes nothing.
  @discardableResult
  public mutating func set(_ field: TimesField, to minute: Int) -> Bool {
    let length = end - start
    var (newStart, newEnd) = (start, end)
    switch (field, respectsEstimate) {
    case (.start, true): (newStart, newEnd) = (minute, minute + length)
    case (.end, true): (newStart, newEnd) = (minute - length, minute)
    case (.start, false): newStart = minute
    case (.end, false): newEnd = minute
    }
    guard newEnd > newStart, newStart >= 0, newEnd <= limit else { return false }
    (start, end) = (newStart, newEnd)
    return true
  }
}
