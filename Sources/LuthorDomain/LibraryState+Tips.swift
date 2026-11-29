/// A tip as the header and its settings list show it: the text and the day it was last shown, nothing else.
public struct TipItem: Equatable, Sendable, Identifiable {
  public let id: TipID
  public var text: String
  /// The day it was last shown; `nil` if never.
  public var lastShown: CalendarDate?

  public init(id: TipID, text: String, lastShown: CalendarDate? = nil) {
    self.id = id
    self.text = text
    self.lastShown = lastShown
  }

  /// What a library starts with, until its tips are changed.
  public static let welcome = TipItem(
    id: .welcome,
    text:
      "A tip shows here once a day. Click it to dismiss it until tomorrow. "
      + "Add, edit or turn off tips in Settings → Tips.")
}

extension LibraryState {
  /// The tips in the order they were made; the welcome tip alone until a tip event changes the list.
  public var tips: [TipItem] {
    tipItems ?? [.welcome]
  }

  /// Whether the header shows tips; on unless turned off.
  public var tipsEnabled: Bool {
    globalSettingValues[.tipsEnabled] != "0"
  }

  /// The tip of the day `day`: none while tips are off or the day's tip was dismissed; the tip already shown
  /// that day; else the next, which is the one never shown, else the one shown longest ago, earlier in the list
  /// first.
  public func tip(on day: CalendarDate) -> TipItem? {
    guard tipsEnabled, globalSettingValues[.tipDismissedOn] != day.isoString else { return nil }
    if let shown = tips.first(where: { $0.lastShown == day }) { return shown }
    return tips.min { lhs, rhs in
      guard let left = lhs.lastShown else { return rhs.lastShown != nil }
      guard let right = rhs.lastShown else { return false }
      return left < right
    }
  }

  mutating func applyTipEvent(_ payload: EventPayload) {
    var list = tips
    switch payload {
    case .tipSet(let written):
      if let index = list.firstIndex(where: { $0.id == written.tipID }) {
        list[index].text = written.text
      } else {
        list.append(TipItem(id: written.tipID, text: written.text))
      }
    case .tipRemoved(let removed):
      list.removeAll { $0.id == removed.tipID }
    case .tipShown(let shown):
      guard let index = list.firstIndex(where: { $0.id == shown.tipID }) else { return }
      list[index].lastShown = shown.day
    default:
      return
    }
    tipItems = list
  }
}
