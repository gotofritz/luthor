/// Writes a tip: makes it, at the end of the list, if no tip has this ID, else changes its text. The day it
/// was last shown stays.
public struct TipSet: Equatable, Codable, Sendable {
  public let tipID: TipID
  public let text: String

  public init(tipID: TipID, text: String) {
    self.tipID = tipID
    self.text = text
  }
}

/// Takes a tip out of the list.
public struct TipRemoved: Equatable, Codable, Sendable {
  public let tipID: TipID

  public init(tipID: TipID) {
    self.tipID = tipID
  }
}

/// Records the day a tip was shown on: the only history a tip keeps, so the one shown longest ago is next.
public struct TipShown: Equatable, Codable, Sendable {
  public let tipID: TipID
  public let day: CalendarDate

  public init(tipID: TipID, day: CalendarDate) {
    self.tipID = tipID
    self.day = day
  }
}
