import Foundation
import LuthorDomain

// Subscribed calendars that fetch themselves: a source ticked "Refresh automatically" is fetched and imported
// again every `refreshMinutes`, with the same upsert as pressing Refresh, so unchanged events write nothing. The app
// calls `refreshDueCalendars()` now and then; what is due is worked out here from the injected clock. A refresh never
// removes anything: the events a calendar no longer has wait as an offer until the user confirms. A failure goes to
// the diagnostics log only, and the next try is an interval later.
extension LibraryViewModel {
  /// Ticks or unticks Refresh automatically for a source and sets the minutes between refreshes, held between
  /// `CalendarSource.minimumRefreshMinutes` and `maximumRefreshMinutes`. Kept on this Mac with the list of sources.
  public func setCalendarAutoRefresh(_ id: String, enabled: Bool, minutes: Int) {
    guard let index = calendarSources.firstIndex(where: { $0.id == id }) else { return }
    let held = min(max(minutes, CalendarSource.minimumRefreshMinutes), CalendarSource.maximumRefreshMinutes)
    guard calendarSources[index].autoRefresh != enabled || calendarSources[index].refreshMinutes != held else {
      return
    }
    calendarSources[index].autoRefresh = enabled
    calendarSources[index].refreshMinutes = held
    onCalendarSourcesChanged?(calendarSources)
  }

  /// Fetches and imports each ticked source whose interval has passed since it was last fetched (by the timer or by
  /// Refresh), one after the other. Never shows an error and never removes an event.
  public func refreshDueCalendars() async {
    for source in calendarSources where source.autoRefresh && isDue(source) {
      await refreshAutomatically(source.id)
    }
  }

  /// The import an automatic refresh made that left events behind that the calendar no longer has, if any are
  /// still on their days: for the user to confirm their removal (`removeMissing`) or keep them.
  public func calendarRemovalOffer(of sourceID: String) -> CalendarImportSession? {
    guard let offer = calendarRemovalOffers[sourceID], !offer.missingEvents.isEmpty else { return nil }
    return offer
  }

  /// Keeps the events of an offer on their days and drops the offer. A later refresh offers them again if the
  /// calendar still lacks them.
  public func dismissCalendarRemovalOffer(of sourceID: String) {
    calendarRemovalOffers[sourceID] = nil
  }

  private func isDue(_ source: CalendarSource) -> Bool {
    guard !calendarsFetching.contains(source.id) else { return false }
    guard let last = calendarFetchedAt[source.id] else { return true }
    let passed = systemClock.instant().timeIntervalSince(last)
    return passed < 0 || passed >= Double(source.refreshMinutes) * 60
  }

  private func refreshAutomatically(_ id: String) async {
    guard let source = calendarSources.first(where: { $0.id == id }) else { return }
    let shown = errorMessage
    let result = await fetchAndImport(source)
    // The import reports a log it cannot write to through `errorMessage`, and a calendar with no events sets it
    // before the failure is known; a timer must not pop either up.
    let reported = errorMessage != shown ? errorMessage : nil
    errorMessage = shown
    switch result {
    case .success(let session):
      if let reported { onDiagnostic?("automatic refresh of “\(source.name)”: \(reported)") }
      guard calendarSources.contains(where: { $0.id == id }) else { return }
      calendarRemovalOffers[id] = session.missingEvents.isEmpty ? nil : session
    case .failure(let failure):
      if !failure.diagnosed { onDiagnostic?("automatic refresh of “\(source.name)”: \(failure.message)") }
    }
  }
}
