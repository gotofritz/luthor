import LuthorDomain

private struct Span: Equatable, Sendable {
  var start: Int
  var end: Int
}

/// The form that sets the times of one planned task, and can also split it in two. Without a split it edits the
/// task's own start and end (a `TimesEditor`); with one it edits the part kept (A) and the new task (B) like a
/// `SplitEditor`. Keeping the original duration is one choice for both: a plain edit moves the other end of the
/// task, a split moves B so the two still add up. Unticking the split keeps B's times, for a split ticked again
/// before the form closes. The plain times and the split are kept apart: unticking the split puts the task's times
/// back as they were, and ticking it again brings the split back, unless the plain times were changed meanwhile, which
/// proposes a new split from them.
public struct TimesForm: Equatable, Sendable {
  private var single: TimesEditor
  private var split: SplitEditor?
  /// The plain times the split was proposed from, to tell whether they changed since.
  private var splitOrigin: Span?
  /// The minute now, if the day shown is today: where a task under way is cut.
  private let now: Int?
  private var wantsDuration: Bool
  /// The minutes after midnight the day ends at; no time may go past it.
  public let limit: Int
  /// Whether the task is split in two.
  public private(set) var splits = false
  /// With a split, B is not put on the day but goes back among the candidates, and its times are off.
  public var deferred = false

  /// A form for a task from `start` to `end`. `keepsDuration` is the choice as it was last left.
  public init(start: Int, end: Int, keepsDuration: Bool, now: Int?, limit: Int) {
    self.single = TimesEditor(start: start, end: end, respectsEstimate: keepsDuration, limit: limit)
    self.now = now
    self.wantsDuration = keepsDuration
    self.limit = limit
  }

  /// Whether the duration can be kept: not when a split finds that the part kept has used the estimate up.
  public var canKeepDuration: Bool { !splits || (split?.canRespectEstimate ?? true) }

  /// Whether the original duration is kept: the choice, unless it cannot be kept.
  public var keepsDuration: Bool { wantsDuration && canKeepDuration }

  /// The times of A and, once there is a split, of B.
  public var times: SplitTimes {
    if splits, let split { return split.times }
    let other = split?.times
    return SplitTimes(
      aStart: single.start, aEnd: single.end, bStart: other?.bStart ?? single.end, bEnd: other?.bEnd ?? single.end)
  }

  /// A time, in minutes after midnight.
  public func time(_ field: SplitField) -> Int {
    let all = times
    switch field {
    case .aStart: return all.aStart
    case .aEnd: return all.aEnd
    case .bStart: return all.bStart
    case .bEnd: return all.bEnd
    }
  }

  /// Whether OK may be pressed: each part that counts ends after it starts, inside the day.
  public var isValid: Bool {
    let all = times
    let aFits = all.aEnd > all.aStart && all.aStart >= 0 && all.aEnd <= limit
    guard splits, !deferred else { return aFits }
    return aFits && all.bEnd > all.bStart && all.bStart >= 0 && all.bEnd <= limit
  }

  /// Chooses whether to keep the original duration, for the plain edit and the split alike.
  public mutating func setKeepsDuration(_ keeps: Bool) {
    wantsDuration = keeps
    single.setRespectsEstimate(keeps)
    split?.setRespectsEstimate(keeps)
  }

  /// Ticks or unticks the split. It is proposed from the plain times the first time, and again when they changed
  /// since; otherwise the split comes back as it was left.
  public mutating func setSplits(_ splitting: Bool) {
    guard splitting != splits else { return }
    let current = Span(start: single.start, end: single.end)
    if splitting, split == nil || splitOrigin != current {
      var proposed = SplitEditor.proposal(
        start: current.start, end: current.end, estimate: current.end - current.start, now: now, limit: limit)
      proposed.setRespectsEstimate(wantsDuration)
      split = proposed
      splitOrigin = current
    }
    splits = splitting
  }

  /// Sets a time to `minute`. Returns whether it was taken; a refused edit changes nothing. B's times can only be
  /// edited while split, and B never starts before A ends (unless B is deferred, which puts it nowhere on the day).
  /// A new start for A that the split cannot absorb, such as Now for a task later in the day, moves the whole task
  /// instead, as it does without a split.
  @discardableResult
  public mutating func set(_ field: SplitField, to minute: Int) -> Bool {
    if splits, var editor = split {
      var taken = editor.set(field, to: minute) && followsOrder(editor.times)
      if !taken, field == .aStart {
        editor = shifted(editor, by: minute - editor.time(.aStart))
        taken = editor.time(.aStart) == minute && followsOrder(editor.times) && fitsDay(editor.times)
      }
      guard taken else { return false }
      split = editor
      return true
    }
    switch field {
    case .aStart: return single.set(.start, to: minute)
    case .aEnd: return single.set(.end, to: minute)
    case .bStart, .bEnd: return false
    }
  }

  /// Sets a time picked on a clock, minutes after midnight. An end is taken on the day first, which with the
  /// duration kept moves the task back to end there; if that is refused it is tried on the day that follows, for an
  /// end after midnight.
  @discardableResult
  public mutating func setClock(_ field: SplitField, toMinuteOfDay minute: Int) -> Bool {
    if set(field, to: minute) { return true }
    guard field == .aEnd || field == .bEnd else { return false }
    return set(field, to: minute + 24 * 60)
  }

  private func followsOrder(_ times: SplitTimes) -> Bool {
    deferred || times.bStart >= times.aEnd
  }

  private func fitsDay(_ times: SplitTimes) -> Bool {
    times.aStart >= 0 && times.bStart >= 0 && times.aEnd <= limit && times.bEnd <= limit
  }

  /// The split with all four times moved by `minutes`.
  private func shifted(_ editor: SplitEditor, by minutes: Int) -> SplitEditor {
    let all = editor.times
    return SplitEditor(
      times: SplitTimes(
        aStart: all.aStart + minutes, aEnd: all.aEnd + minutes, bStart: all.bStart + minutes,
        bEnd: all.bEnd + minutes),
      respectsEstimate: editor.respectsEstimate, canRespectEstimate: editor.canRespectEstimate, limit: limit)
  }
}
