/// Tips: the list in the settings, and the one the header shows each day.
extension Commands {
  /// Adds a tip with this text, trimmed, at the end of the list; a blank text is refused.
  public func addTip(_ text: String, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let text = try Self.tipText(text)
    return [envelope(EventID(ids.next()), .tipSet(TipSet(tipID: TipID(ids.next()), text: text)), log: log)]
  }

  /// Changes the text of a tip; a blank text and a tip that does not exist are refused.
  public func editTip(_ tipID: TipID, text: String, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let text = try Self.tipText(text)
    guard let tip = libraryState(from: log).tips.first(where: { $0.id == tipID }) else { throw .noTip(tipID) }
    guard tip.text != text else { return [] }
    return [envelope(EventID(ids.next()), .tipSet(TipSet(tipID: tipID, text: text)), log: log)]
  }

  /// Takes a tip out of the list.
  public func removeTip(_ tipID: TipID, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    guard libraryState(from: log).tips.contains(where: { $0.id == tipID }) else { throw .noTip(tipID) }
    return [envelope(EventID(ids.next()), .tipRemoved(TipRemoved(tipID: tipID)), log: log)]
  }

  /// Records that the tip of `day` is shown, so the next day moves on to the following one. Writes nothing
  /// when tips are off, the list is empty or the day's tip has been recorded.
  public func showTip(on day: CalendarDate, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    guard let tip = libraryState(from: log).tip(on: day), tip.lastShown != day else { return [] }
    return [envelope(EventID(ids.next()), .tipShown(TipShown(tipID: tip.id, day: day)), log: log)]
  }

  /// Hides the tip for `day`.
  public func dismissTip(on day: CalendarDate, log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    try changeSetting(.tipDismissedOn, to: day.isoString, log: log)
  }

  /// Makes a tip of each non-blank line of `text`, trimmed, after the tips there; with `replacing`, the tips
  /// there are removed first. When appending, a line a tip already has, or an earlier line repeats, is skipped.
  /// Text with no line writes nothing, so a replace cannot empty the list.
  public func importTips(_ text: String, replacing: Bool, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    let lines = text.split(whereSeparator: \.isNewline).map { Self.trimmed(String($0)) }.filter { !$0.isEmpty }
    let current = libraryState(from: log).tips
    var known = Set(replacing ? [] : current.map(\.text))
    let fresh = lines.filter { known.insert($0).inserted }
    guard !fresh.isEmpty else { return [] }
    var payloads: [EventPayload] = replacing ? current.map { .tipRemoved(TipRemoved(tipID: $0.id)) } : []
    payloads += fresh.map { .tipSet(TipSet(tipID: TipID(ids.next()), text: $0)) }
    var events: [EventEnvelope] = []
    for payload in payloads {
      events.append(envelope(EventID(ids.next()), payload, log: log + events))
    }
    return events
  }

  private static func tipText(_ text: String) throws(CommandError) -> String {
    let trimmed = trimmed(text)
    guard !trimmed.isEmpty else { throw .blankTip }
    return trimmed
  }
}
