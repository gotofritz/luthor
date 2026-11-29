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

  /// Picks the tip of `day` if none was picked yet, and records it as shown. The pick is among the tips never
  /// shown; when there are none, every tip but the last shown is rewound first (a list of one shows that tip
  /// again). `choosing` gives an index below the count it is given, as a random number would: the domain has
  /// none of its own. Writes nothing when tips are off, the list is empty, the day's tip was picked or it
  /// was dismissed.
  public func showTip(
    on day: CalendarDate, choosing: (Int) -> Int, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    let state = libraryState(from: log)
    guard state.tipsEnabled, !state.tips.isEmpty, state.globalSettingValue(.tipDismissedOn) != day.isoString,
      !state.tips.contains(where: { $0.lastShown == day })
    else { return [] }
    var payloads: [EventPayload] = []
    var candidates = state.tips.filter { $0.lastShown == nil }
    if candidates.isEmpty, let last = state.lastShownTip {
      payloads.append(.tipsRewound(TipsRewound(keeping: last.id)))
      candidates = state.tips.filter { $0.id != last.id }
      if candidates.isEmpty { candidates = state.tips }
    }
    let index = min(max(choosing(candidates.count), 0), candidates.count - 1)
    payloads.append(.tipShown(TipShown(tipID: candidates[index].id, day: day)))
    var events: [EventEnvelope] = []
    for payload in payloads {
      events.append(envelope(EventID(ids.next()), payload, log: log + events))
    }
    return events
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
