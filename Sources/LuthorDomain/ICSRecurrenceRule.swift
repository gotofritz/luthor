/// One `BYDAY` entry: a weekday, with the place in the month or year it is wanted at (`2TU` is the second Tuesday,
/// `-1FR` the last Friday) or `nil` for every such weekday.
public struct ICSWeekdayRule: Equatable, Sendable {
  public let weekday: Weekday
  public let ordinal: Int?
}

/// A repeat rule (`RRULE`) of an `.ics` event, as far as it is understood: daily, weekly, monthly and yearly
/// repeats with `INTERVAL`, `COUNT`, `UNTIL`, `BYDAY`, `BYMONTHDAY`, `BYMONTH`, `BYSETPOS` and `WKST`. A rule that
/// uses anything else (hourly repeats, `BYWEEKNO`, `BYYEARDAY`…) is not read, so it is never half-expanded.
public struct ICSRecurrenceRule: Equatable, Sendable {
  public enum Frequency: Sendable {
    case daily, weekly, monthly, yearly
  }

  public let frequency: Frequency
  public let interval: Int
  public let count: Int?
  /// The last day an occurrence may fall on (the time of day of an `UNTIL` is not looked at).
  public let until: CalendarDate?
  public let byDay: [ICSWeekdayRule]
  public let byMonthDay: [Int]
  public let byMonth: [Int]
  public let bySetPosition: [Int]
  public let weekStart: Weekday

  /// Reads the value of an `RRULE`; `nil` for a rule that is not understood.
  init?(_ text: String) {
    var parts: [String: String] = [:]
    for item in text.split(separator: ";") {
      guard let equals = item.firstIndex(of: "=") else { return nil }
      let value = String(item[item.index(after: equals)...])
      guard !value.isEmpty else { return nil }
      parts[item[..<equals].uppercased()] = value
    }
    let known: Set<String> = [
      "FREQ", "INTERVAL", "COUNT", "UNTIL", "BYDAY", "BYMONTHDAY", "BYMONTH", "BYSETPOS", "WKST",
    ]
    guard parts.keys.allSatisfy(known.contains),
      let frequency = parts["FREQ"].flatMap(Self.frequency(_:))
    else { return nil }
    self.frequency = frequency
    guard let interval = Self.positive(parts["INTERVAL"], default: 1),
      let limits = Self.limits(count: parts["COUNT"], until: parts["UNTIL"])
    else { return nil }
    self.interval = interval
    count = limits.count
    until = limits.until
    guard let byDay = Self.weekdayRules(parts["BYDAY"], ordinals: frequency == .monthly || frequency == .yearly),
      let byMonthDay = Self.integers(parts["BYMONTHDAY"], within: 1...31, signed: true),
      let byMonth = Self.integers(parts["BYMONTH"], within: 1...12, signed: false),
      let bySetPosition = Self.integers(parts["BYSETPOS"], within: 1...366, signed: true)
    else { return nil }
    self.byDay = byDay
    self.byMonthDay = byMonthDay
    self.byMonth = byMonth
    self.bySetPosition = bySetPosition
    if let name = parts["WKST"] {
      guard let weekday = Self.weekday(name) else { return nil }
      weekStart = weekday
    } else {
      weekStart = .monday
    }
  }

  /// The days of the occurrences from `start` (the first one, always) up to `last`, in order.
  func days(from start: CalendarDate, through last: CalendarDate) -> [CalendarDate] {
    guard start <= last else { return [] }
    let limit = min(last, until ?? last)
    var found: [CalendarDate] = []
    var index = 0
    while let first = periodStart(index, from: start), first <= limit {
      for day in periodDays(startingAt: first, from: start) where day >= start && day <= limit {
        found.append(day)
      }
      if let count, found.count >= count { break }
      index += interval
    }
    if found.first != start { found.insert(start, at: 0) }
    if let count { found = Array(found.prefix(count)) }
    return found
  }

  // MARK: Periods

  /// The first day of the `index`th period (day, week, month or year) counted from the one `start` is in.
  private func periodStart(_ index: Int, from start: CalendarDate) -> CalendarDate? {
    switch frequency {
    case .daily:
      return start.adding(days: index)
    case .weekly:
      let back = (Self.position(of: start.weekday) - Self.position(of: weekStart) + 7) % 7
      return start.adding(days: 7 * index - back)
    case .monthly:
      let total = start.year * 12 + start.month - 1 + index
      return CalendarDate(year: total / 12, month: total % 12 + 1, day: 1)
    case .yearly:
      return CalendarDate(year: start.year + index, month: 1, day: 1)
    }
  }

  /// The days of the period that begins on `first` that the rule picks, in order.
  private func periodDays(startingAt first: CalendarDate, from start: CalendarDate) -> [CalendarDate] {
    var days: [CalendarDate]
    switch frequency {
    case .daily:
      days = [first].filter(matchesWeekday).filter(matchesMonthDay)
    case .weekly:
      let wanted = byDay.isEmpty ? [start.weekday] : byDay.map(\.weekday)
      days = (0..<7).map { first.adding(days: $0) }.filter { wanted.contains($0.weekday) }.filter(matchesMonthDay)
    case .monthly:
      days = monthDays(year: first.year, month: first.month, start: start)
    case .yearly:
      if byMonth.isEmpty && byMonthDay.isEmpty && !byDay.isEmpty {
        days = weekdayDays(
          from: CalendarDate(year: first.year, month: 1, day: 1), to: first.adding(years: 1).adding(days: -1))
      } else {
        let months =
          !byMonth.isEmpty ? byMonth : (byMonthDay.isEmpty && byDay.isEmpty ? [start.month] : Array(1...12))
        days = months.flatMap { monthDays(year: first.year, month: $0, start: start) }
      }
    }
    if !byMonth.isEmpty { days = days.filter { byMonth.contains($0.month) } }
    days = Array(Set(days)).sorted()
    guard !bySetPosition.isEmpty else { return days }
    let picked = bySetPosition.compactMap { position -> CalendarDate? in
      let slot = position > 0 ? position - 1 : days.count + position
      return days.indices.contains(slot) ? days[slot] : nil
    }
    return Array(Set(picked)).sorted()
  }

  /// The days of one month: those of `BYMONTHDAY`, narrowed to the weekdays of `BYDAY` if both are there; else
  /// the weekdays of `BYDAY` (with their place in the month); else the day of the start, if the month has it.
  private func monthDays(year: Int, month: Int, start: CalendarDate) -> [CalendarDate] {
    let length = CalendarDate.daysIn(month: month, of: year)
    if !byMonthDay.isEmpty {
      let days = byMonthDay.compactMap { number -> CalendarDate? in
        let day = number > 0 ? number : length + number + 1
        return CalendarDate(year: year, month: month, day: day)
      }
      return days.filter(matchesWeekday)
    }
    if !byDay.isEmpty, let first = CalendarDate(year: year, month: month, day: 1),
      let last = CalendarDate(year: year, month: month, day: length)
    {
      return weekdayDays(from: first, to: last)
    }
    return CalendarDate(year: year, month: month, day: start.day).map { [$0] } ?? []
  }

  /// The days from `first` to `last` that `BYDAY` names, with an ordinal counting inside that stretch.
  private func weekdayDays(from first: CalendarDate?, to last: CalendarDate) -> [CalendarDate] {
    guard let first, first <= last else { return [] }
    var all: [CalendarDate] = []
    var day = first
    while day <= last {
      all.append(day)
      day = day.adding(days: 1)
    }
    return byDay.flatMap { rule -> [CalendarDate] in
      let same = all.filter { $0.weekday == rule.weekday }
      guard let ordinal = rule.ordinal else { return same }
      let slot = ordinal > 0 ? ordinal - 1 : same.count + ordinal
      return same.indices.contains(slot) ? [same[slot]] : []
    }
  }

  private func matchesWeekday(_ day: CalendarDate) -> Bool {
    byDay.isEmpty || byDay.contains { $0.weekday == day.weekday }
  }

  private func matchesMonthDay(_ day: CalendarDate) -> Bool {
    guard !byMonthDay.isEmpty else { return true }
    let length = CalendarDate.daysIn(month: day.month, of: day.year)
    return byMonthDay.contains { $0 == day.day || $0 == day.day - length - 1 }
  }

  // MARK: Reading

  private static func position(of weekday: Weekday) -> Int {
    Weekday.allCases.firstIndex(of: weekday) ?? 0
  }

  private static func frequency(_ text: String) -> Frequency? {
    switch text.uppercased() {
    case "DAILY": .daily
    case "WEEKLY": .weekly
    case "MONTHLY": .monthly
    case "YEARLY": .yearly
    default: nil
    }
  }

  private static func weekday(_ text: String) -> Weekday? {
    switch text.uppercased() {
    case "MO": .monday
    case "TU": .tuesday
    case "WE": .wednesday
    case "TH": .thursday
    case "FR": .friday
    case "SA": .saturday
    case "SU": .sunday
    default: nil
    }
  }

  /// The `COUNT` and `UNTIL` of a rule, each `nil` when absent; the whole is `nil` when one is present and unreadable.
  private static func limits(count: String?, until: String?) -> (count: Int?, until: CalendarDate?)? {
    var number: Int?
    var day: CalendarDate?
    if let count {
      guard let parsed = Int(count), parsed >= 1 else { return nil }
      number = parsed
    }
    if let until {
      guard let parsed = ICSParser.date(Array(until.utf8).prefix(8)) else { return nil }
      day = parsed
    }
    return (number, day)
  }

  /// A whole number of at least 1, or `fallback` if absent; `nil` if present and not one.
  private static func positive(_ text: String?, default fallback: Int) -> Int? {
    guard let text else { return fallback }
    guard let number = Int(text), number >= 1 else { return nil }
    return number
  }

  private static func integers(_ text: String?, within range: ClosedRange<Int>, signed: Bool) -> [Int]? {
    guard let text else { return [] }
    var numbers: [Int] = []
    for item in text.split(separator: ",") {
      guard let number = Int(item), range.contains(abs(number)), signed || number > 0 else { return nil }
      numbers.append(number)
    }
    return numbers
  }

  private static func weekdayRules(_ text: String?, ordinals allowed: Bool) -> [ICSWeekdayRule]? {
    guard let text else { return [] }
    var rules: [ICSWeekdayRule] = []
    for item in text.split(separator: ",") {
      guard item.count >= 2, let weekday = weekday(String(item.suffix(2))) else { return nil }
      let prefix = item.dropLast(2)
      if prefix.isEmpty {
        rules.append(ICSWeekdayRule(weekday: weekday, ordinal: nil))
      } else {
        guard let ordinal = Int(prefix), ordinal != 0, abs(ordinal) <= 53 else { return nil }
        rules.append(ICSWeekdayRule(weekday: weekday, ordinal: allowed ? ordinal : nil))
      }
    }
    return rules
  }
}
