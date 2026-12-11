import Foundation
import LuthorDomain

// Subscribed calendars: a name, a secret address and a context, kept on this Mac, and one action that fetches the
// calendar and imports it as a file would be. The address goes to the vault and nowhere else: not the log, not the
// list of sources, not a message.
extension LibraryViewModel {
  /// Adds a calendar source feeding `context`. The address may be `https`, `http` or `webcal` (kept as `https`).
  /// Returns `false` with `errorMessage` set, and adds nothing, for a blank name, a name another source has, an
  /// address that is not a web address or a context that does not exist. The message never repeats the address.
  @discardableResult
  public func addCalendarSource(name: String, address: String, context: ContextID) -> Bool {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return refuseCalendarSource("A calendar needs a name.") }
    guard !calendarSources.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
      return refuseCalendarSource("Another calendar is already called “\(name)”.")
    }
    guard let url = Self.calendarAddress(address) else {
      return refuseCalendarSource("That is not a web address (https://… or webcal://…).")
    }
    guard contexts.contains(where: { $0.id == context }) else {
      return refuseCalendarSource("That context no longer exists.")
    }
    let source = CalendarSource(id: UUID().uuidString, name: name, contextID: context)
    do {
      try calendarURLs.keep(url, for: source.id)
    } catch {
      return refuseCalendarSource("The address could not be kept: \(error.localizedDescription)")
    }
    calendarSources.append(source)
    onCalendarSourcesChanged?(calendarSources)
    return true
  }

  /// Takes a source off the list and forgets its address. The events it imported stay on their days.
  public func removeCalendarSource(_ id: String) {
    guard calendarSources.contains(where: { $0.id == id }) else { return }
    do {
      try calendarURLs.forget(id)
    } catch {
      errorMessage = "The address could not be forgotten: \(error.localizedDescription)"
      return
    }
    calendarSources.removeAll { $0.id == id }
    calendarRemovalOffers[id] = nil
    calendarFetchedAt[id] = nil
    onCalendarSourcesChanged?(calendarSources)
  }

  /// Fetches the calendar of a source and imports what it holds into the source's context, from today to the
  /// furthest day allowed, as importing the file would. The session returned has run: its result says what was
  /// written and which held events the calendar no longer has, still on their days until `removeMissing`.
  /// `nil` with `errorMessage` set, and nothing written, when the address is not held on this Mac, the fetch fails,
  /// the calendar holds no event or the source's context is gone.
  public func refreshCalendarSource(_ id: String) async -> CalendarImportSession? {
    guard let source = calendarSources.first(where: { $0.id == id }) else { return nil }
    errorMessage = nil
    switch await fetchAndImport(source) {
    case .success(let session):
      calendarRemovalOffers[id] = nil
      return errorMessage == nil ? session : nil
    case .failure(let failure):
      errorMessage = failure.message
      return nil
    }
  }

  /// Why a refresh did not import, in words that never repeat the address.
  struct CalendarRefreshFailure: Error {
    let message: String
    /// Whether the diagnostics log was already told (a failed fetch is told where it happens).
    let diagnosed: Bool
  }

  /// One fetch and import of a source, the same for the button and the timer. Notes when it began, so the next
  /// automatic refresh is an interval after it whether this one worked or not.
  func fetchAndImport(_ source: CalendarSource) async -> Result<CalendarImportSession, CalendarRefreshFailure> {
    calendarFetchedAt[source.id] = systemClock.instant()
    calendarsFetching.insert(source.id)
    defer { calendarsFetching.remove(source.id) }
    guard contexts.contains(where: { $0.id == source.contextID }) else {
      return .failure(.init(message: "The context of “\(source.name)” no longer exists.", diagnosed: false))
    }
    let address: URL
    do {
      guard let held = try calendarURLs.address(of: source.id) else {
        return .failure(
          .init(
            message: "This Mac does not hold the address of “\(source.name)”. Remove it and add it again.",
            diagnosed: false))
      }
      address = held
    } catch {
      return .failure(
        .init(
          message: "The address of “\(source.name)” could not be read: \(error.localizedDescription)",
          diagnosed: false))
    }
    let text: String
    do {
      text = try await calendarFetcher.fetch(address)
    } catch {
      onDiagnostic?("cannot fetch calendar “\(source.name)”: \(error.localizedDescription)")
      return .failure(
        .init(message: "“\(source.name)” could not be fetched: \(error.localizedDescription)", diagnosed: true))
    }
    guard let session = beginCalendarImport(text: text, name: source.name, context: source.contextID) else {
      return .failure(.init(message: "No events were found in “\(source.name)”.", diagnosed: false))
    }
    session.importEvents()
    return .success(session)
  }

  private func refuseCalendarSource(_ message: String) -> Bool {
    errorMessage = message
    return false
  }

  /// The address as a web address, `webcal` read as `https`; `nil` for anything else.
  static func calendarAddress(_ text: String) -> URL? {
    var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.lowercased().hasPrefix("webcal://") { text = "https://" + text.dropFirst("webcal://".count) }
    guard let url = URL(string: text), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
      let host = url.host, !host.isEmpty
    else { return nil }
    return url
  }
}
