import Foundation

/// A time of day, given in minutes after midnight, as `09:00`; past midnight it starts again, so
/// 25:00 is `01:00`.
public func clockText(_ minutes: Int) -> String {
  let hours = minutes / 60 % 24
  let rest = minutes % 60
  return (hours < 10 ? "0" : "") + "\(hours):" + (rest < 10 ? "0" : "") + "\(rest)"
}

/// What a block of the day calendar says when hovered: `09:00 - 09:30 title`, the times in minutes after midnight.
public func blockTip(start: Int, end: Int, title: String) -> String {
  "\(clockText(start)) - \(clockText(end)) \(title)"
}

/// The minute after midnight a pointer `fromTop` points down the hour grid, to the minute: the grid starts at
/// `firstHour` and each hour is `hourHeight` tall. Never before midnight.
public func gridMinute(fromTop: Double, firstHour: Int, hourHeight: Double) -> Int {
  max(firstHour * 60 + Int(fromTop / hourHeight * 60), 0)
}
