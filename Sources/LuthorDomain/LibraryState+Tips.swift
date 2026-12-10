/// A tip as the header and its settings list show it: the text and the day it was last shown, nothing else.
public struct TipItem: Equatable, Sendable, Identifiable, Codable {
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

  /// The tip shown on the day `day`; none while tips are off, if none was picked yet that day, or if it was
  /// dismissed that day. Which tip a day gets is picked when the day's first Mac shows one (`Commands.showTip`).
  public func tip(on day: CalendarDate) -> TipItem? {
    guard tipsEnabled, globalSettingValues[.tipDismissedOn] != day.isoString else { return nil }
    return tips.first { $0.lastShown == day }
  }

  /// The tip shown last: the one with the latest day, the later of two in the list if they share it.
  var lastShownTip: TipItem? {
    var latest: TipItem?
    for tip in tips {
      guard let day = tip.lastShown else { continue }
      if let current = latest?.lastShown, day < current { continue }
      latest = tip
    }
    return latest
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
    case .tipsRewound(let rewound):
      for index in list.indices where list[index].id != rewound.keeping { list[index].lastShown = nil }
    default:
      return
    }
    tipItems = list
  }
}
