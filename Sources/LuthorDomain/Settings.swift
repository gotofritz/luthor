/// A day of the week, Monday first.
public enum Weekday: String, Sendable, CaseIterable, Codable, Hashable {
  public init(from decoder: any Decoder) throws { self = try Self.decodeKnown(from: decoder) }

  case monday, tuesday, wednesday, thursday, friday, saturday, sunday
}

/// A stretch of one day, in minutes after midnight: a block of untracked time.
public struct DayHours: Equatable, Sendable {
  /// The latest minute any stretch may end at, 06:00 the next day: the day may run on past midnight up to the
  /// time it changes (a setting, at most 06:00), and these minutes still count as that day.
  public static let latest = 30 * 60

  public let start: Int
  public let end: Int

  public init(start: Int, end: Int) {
    self.start = start
    self.end = end
  }

  /// Whether it is a stretch within one day: it starts before it ends, and both fall on that day (or before
  /// the day changes, after midnight).
  public var isValid: Bool {
    start >= 0 && end <= Self.latest && start < end
  }
}

/// One configurable value a context, or the whole library, plans with. The log carries only changes
/// (`SettingChanged`); `Settings` is what the domain resolves them to. A key `apply(_:)` does not
/// recognise is ignored, so an old build survives a newer log.
public enum SettingKey: String, Codable, Sendable, CaseIterable, Hashable {
  /// Minutes an unestimated task counts as.
  case defaultEstimateMinutes
  /// The minute after midnight a day's tasks are laid out from when they have no start of their own.
  case dayStart
  /// The default context; nothing reads it since the CLI was removed. Global only; a context cannot override
  /// which context is the default.
  case defaultContextID
  /// The `ThemeAccent` a context is drawn in, by its raw value; per context, so each context looks its own.
  case themeAccent
  /// The time after midnight at which one day changes into the next, in minutes after midnight; global.
  case dayChangesAt
  /// The priority (`A`, `B`, `C` or `someday`) and the estimate in minutes a new top-level project starts with;
  /// without them, none.
  case defaultProjectPriority, defaultProjectEstimateMinutes
  /// Whether the header shows a tip (`0` for off; global), and the day (`2026-10-19`) its tip was dismissed.
  case tipsEnabled, tipDismissedOn
  /// How many months ahead of today an imported calendar is read, at most; global.
  case maxCalendarFutureMonths
}

/// The colours a context can take as its accent. Names only: which colour each one is lives in the app.
public enum ThemeAccent: String, Codable, Sendable, CaseIterable, Hashable {
  case navy, alpine, glacier, forest, plum, graphite, red, sunflower
}

/// The planning numbers a context resolves to: its own overrides, then the global values, then the
/// built-in defaults. Never stored itself; computed by `LibraryState` from `SettingChanged` events on
/// replay.
public struct Settings: Equatable, Sendable {
  public static let defaultEstimateMinutes = 5
  /// 09:00: where a day's tasks start when they have no start of their own.
  public static let defaultDayStart = 9 * 60
  /// 04:00: a day lasts until then, so one that ends at 01:00 is not cut at midnight.
  public static let defaultDayChangesAt = 4 * 60
  /// The latest time the day may change at, 06:00.
  public static let latestDayChangesAt = 6 * 60
  /// A calendar import reaches 6 months ahead unless set otherwise, and never beyond 5 years.
  public static let defaultMaxCalendarFutureMonths = 6
  public static let maxCalendarFutureMonthsLimit = 60

  public let defaultEstimateMinutes: Int
  /// The minute after midnight a day's tasks are laid out from.
  public let dayStart: Int
  /// The accent the context is drawn in.
  public let themeAccent: ThemeAccent
  /// When the day changes, in minutes after midnight.
  public let dayChangesAt: Int
  /// What a new top-level project starts with: its priority and its estimate in minutes; `nil` for none.
  public let defaultProjectPriority: Priority?
  public let defaultProjectEstimate: Int?
  /// The furthest a calendar import reaches, in months from today.
  public let maxCalendarFutureMonths: Int

  /// The last minute a day reaches, counted from its own midnight: the next midnight and the time the day
  /// changes.
  public var dayLimit: Int { 24 * 60 + dayChangesAt }

  public init(
    defaultEstimateMinutes: Int, dayStart: Int = Settings.defaultDayStart, themeAccent: ThemeAccent = .navy,
    dayChangesAt: Int = Settings.defaultDayChangesAt, defaultProjectPriority: Priority? = nil,
    defaultProjectEstimate: Int? = nil, maxCalendarFutureMonths: Int = Settings.defaultMaxCalendarFutureMonths
  ) {
    self.maxCalendarFutureMonths = maxCalendarFutureMonths
    self.defaultProjectPriority = defaultProjectPriority
    self.defaultProjectEstimate = defaultProjectEstimate
    self.dayChangesAt = dayChangesAt
    self.defaultEstimateMinutes = defaultEstimateMinutes
    self.dayStart = dayStart
    self.themeAccent = themeAccent
  }
}

// Resolving `Settings` from the raw values `LibraryState` holds, and applying the one event that
// changes them. In its own file (SwiftLint file_length) rather than suppressed.
extension LibraryState {
  /// Sets or, with no value, clears a global or per-context setting. Ignores a key this build does not
  /// recognise.
  mutating func change(_ changed: SettingChanged) {
    guard let key = SettingKey(rawValue: changed.key) else { return ignore(.unknownSetting) }
    if let contextID = changed.contextID {
      guard !deletedContexts.contains(contextID) else { return ignore(.contextMissing) }
      if let value = changed.value {
        contextSettingOverrides[contextID, default: [:]][key] = value
      } else {
        contextSettingOverrides[contextID]?.removeValue(forKey: key)
      }
    } else if let value = changed.value {
      globalSettingValues[key] = value
    } else {
      globalSettingValues.removeValue(forKey: key)
    }
  }

  /// The settings the context `contextID` plans with: its own overrides, then the global values, then the
  /// built-in defaults.
  public func settings(for contextID: ContextID) -> Settings {
    resolvedSettings(override: contextSettingOverrides[contextID] ?? [:])
  }

  /// The settings with no per-context override applied.
  public var globalSettings: Settings {
    resolvedSettings(override: [:])
  }

  /// Whether `key` is overridden for the context `contextID`, rather than inherited from the global value.
  public func isOverridden(_ key: SettingKey, in contextID: ContextID) -> Bool {
    contextSettingOverrides[contextID]?[key] != nil
  }

  /// The default context: the one chosen in settings, or the
  /// built-in default context if none was chosen or the one chosen no longer exists.
  public var defaultContextID: ContextID {
    let chosen = globalSettingValues[.defaultContextID].map(ContextID.init) ?? .default
    return hasContext(chosen) ? chosen : (hasContext(.default) ? .default : contexts.first?.id ?? .default)
  }

  func globalSettingValue(_ key: SettingKey) -> String? {
    globalSettingValues[key]
  }

  func overrideValue(_ key: SettingKey, in contextID: ContextID) -> String? {
    contextSettingOverrides[contextID]?[key]
  }

  private func resolvedSettings(override: [SettingKey: String]) -> Settings {
    func value(_ key: SettingKey) -> String? { override[key] ?? globalSettingValues[key] }
    var dayStart = Settings.defaultDayStart
    if let start = value(.dayStart).flatMap(Int.init), (0..<DayHours.latest).contains(start) {
      dayStart = start
    }
    var dayChangesAt = Settings.defaultDayChangesAt
    if let changesAt = value(.dayChangesAt).flatMap(Int.init), (0...Settings.latestDayChangesAt).contains(changesAt) {
      dayChangesAt = changesAt
    }
    var futureMonths = Settings.defaultMaxCalendarFutureMonths
    if let months = value(.maxCalendarFutureMonths).flatMap(Int.init),
      (1...Settings.maxCalendarFutureMonthsLimit).contains(months)
    {
      futureMonths = months
    }
    return Settings(
      defaultEstimateMinutes: value(.defaultEstimateMinutes).flatMap(Int.init) ?? Settings.defaultEstimateMinutes,
      dayStart: dayStart,
      themeAccent: value(.themeAccent).flatMap(ThemeAccent.init) ?? .navy,
      dayChangesAt: dayChangesAt,
      defaultProjectPriority: value(.defaultProjectPriority).flatMap(Priority.init),
      defaultProjectEstimate: value(.defaultProjectEstimateMinutes).flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil },
      maxCalendarFutureMonths: futureMonths
    )
  }
}
