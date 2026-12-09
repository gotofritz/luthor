import LuthorDomain

// Settings: global values and per-context overrides. In its own file (SwiftLint file_length) rather
// than suppressed.
extension LibraryViewModel {
  /// Changes a global setting, or with `nil` clears it back to the built-in default.
  public func changeGlobalSetting(_ key: SettingKey, to value: String?) {
    perform { (log) throws(CommandError) in try commands.changeSetting(key, to: value, log: log) }
  }

  /// Overrides a setting for the context `contextID`, or with `nil` clears the override back to the global value.
  public func changeSetting(_ key: SettingKey, to value: String?, for contextID: ContextID) {
    perform { (log) throws(CommandError) in try commands.changeSetting(key, to: value, for: contextID, log: log) }
  }

  /// Overrides a setting for the current context, or with `nil` clears the override back to the global
  /// value.
  public func changeSettingForCurrentContext(_ key: SettingKey, to value: String?) {
    changeSetting(key, to: value, for: currentContext)
  }

  /// The settings the context `contextID` plans with, which need not be the context shown.
  public func settings(of contextID: ContextID) -> Settings {
    settingsByContext[contextID] ?? state.settings(for: contextID)
  }

  /// The last minute of the day shown, counted from its midnight: the day runs on past midnight until the time
  /// the day changes.
  public var dayLimit: Int {
    settings(of: currentContext).dayLimit
  }

  /// Changes when the day changes, in minutes after midnight, or with `nil` clears it back to 04:00.
  public func changeGlobalDayChangesAt(_ minutes: Int?) {
    changeGlobalSetting(.dayChangesAt, to: minutes.map(String.init))
  }

  /// Changes how many months ahead of today a calendar import reaches, or with `nil` clears it back to 6.
  public func changeGlobalMaxCalendarFutureMonths(_ months: Int?) {
    changeGlobalSetting(.maxCalendarFutureMonths, to: months.map(String.init))
  }

  /// Whether `key` is overridden for the context `contextID`, rather than inherited from the global value.
  public func isOverridden(_ key: SettingKey, in contextID: ContextID) -> Bool {
    overriddenKeysByContext[contextID]?.contains(key) ?? state.isOverridden(key, in: contextID)
  }

  /// Overrides the accent of the context `contextID`, or with `nil` clears the override.
  public func changeAccent(_ accent: ThemeAccent?, for contextID: ContextID) {
    changeSetting(.themeAccent, to: accent?.rawValue, for: contextID)
  }

  /// Opens the settings view on the context `contextID`, which need not be the context shown.
  public func editContext(_ contextID: ContextID) {
    show(.settings)
    contextBeingEdited = contextID
  }

  /// The context whose settings the settings view shows: the one picked, else the context shown.
  public var contextEdited: ContextID {
    contextBeingEdited ?? currentContext
  }

  /// Changes the minute after midnight a day's tasks are laid out from, or with `nil` clears it back to 09:00.
  public func changeGlobalDayStart(_ minutes: Int?) {
    changeGlobalSetting(.dayStart, to: minutes.map(String.init))
  }

  /// Changes the global accent, or with `nil` clears it back to the built-in one.
  public func changeGlobalAccent(_ accent: ThemeAccent?) {
    changeGlobalSetting(.themeAccent, to: accent?.rawValue)
  }

  /// Overrides the accent for the current context, or with `nil` clears the override.
  public func changeAccentForCurrentContext(_ accent: ThemeAccent?) {
    changeAccent(accent, for: currentContext)
  }

  /// Whether `key` is overridden for the current context, rather than inherited from the global value.
  public func isOverriddenForCurrentContext(_ key: SettingKey) -> Bool {
    isOverridden(key, in: currentContext)
  }

  /// Sets the default context.
  public func setDefaultContext(_ contextID: ContextID) {
    perform { (log) throws(CommandError) in try commands.setDefaultContext(contextID, log: log) }
  }
}
