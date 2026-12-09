import LuthorDomain

// Calendar import: the events of an `.ics` file, and the imported events a day shows.
extension LibraryViewModel {
  /// The imported events of the current context that run on `date`, whole-day ones first.
  public func importedEvents(on date: CalendarDate) -> [ImportedEvent] {
    observing { $0.importedEvents(in: currentContext, on: date) }
  }

  /// The imported event with this identity, if one is held.
  public func importedEvent(_ key: ImportedEventKey) -> ImportedEvent? {
    observing { $0.importedEvent(key) }
  }

  /// The imported calendar events of the day shown that have times, where they stand: they never move.
  public var planEvents: [DayEvent] {
    shownLayout.events
  }

  /// The imported events of whole days that cover the day shown.
  public var planAllDayEvents: [ImportedEvent] {
    plan.allDayEvents
  }

  /// Reads the text of an `.ics` file and starts an import of it into the current context, under the calendar
  /// name `name`, which with an event's `UID` identifies it: importing a file with the same name again updates the
  /// events rather than adding them twice. Repeating events become one event for each occurrence. `nil` with `errorMessage` set when the text holds no event.
  /// The events go into `context`, the current one unless another is given.
  public func beginCalendarImport(text: String, name: String, context: ContextID? = nil) -> CalendarImportSession? {
    let today = clock()
    let latest = today.adding(months: globalSettings.maxCalendarFutureMonths)
    // Repeating events are expanded from a year back to the furthest day allowed; a rule that never ends is cut there.
    let conversion = ICSDraftConverter(timeZone: systemClock.timeZone)
      .convert(ICSParser.parse(text), expandingIn: today.adding(days: -366)...latest)
    guard let first = conversion.drafts.first else {
      errorMessage = "No events were found in that file."
      return nil
    }
    let source = conversion.drafts.dropFirst().reduce(first.start...first.end) {
      min($0.lowerBound, $1.start)...max($0.upperBound, $1.end)
    }
    return CalendarImportSession(
      library: self, calendarID: name, contextID: context ?? currentContext, conversion: conversion,
      sourceRange: source, today: today,
      latestDay: latest)
  }

  /// Writes what the calendar holds in `range`; the events held that it no longer has come back, not removed.
  func importCalendar(
    _ drafts: [ImportedEventDraft], calendarID: String, in contextID: ContextID, range: ClosedRange<CalendarDate>
  ) -> (count: Int, missing: [ImportedEvent]) {
    var missing: [ImportedEventKey] = []
    let written = perform(recordsUndo: false, reportsFailure: true) { (log) throws(CommandError) in
      let result = try commands.importCalendar(
        drafts, calendarID: calendarID, in: contextID, range: range, log: log)
      missing = result.missing
      return result.events
    }
    return (written.count, missing.compactMap { importedEvent($0) })
  }

  /// Takes the imported events off their days: the ones the user confirmed the source no longer has.
  func removeImportedEvents(_ keys: [ImportedEventKey]) {
    _ = perform(recordsUndo: false, reportsFailure: true) { (log) throws(CommandError) in
      commands.removeImportedEvents(keys, log: log)
    }
  }
}
