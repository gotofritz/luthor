import Foundation
import LuthorDomain

/// A calendar this Mac subscribes to: a name, and the context its events feed. The address of the calendar is a
/// secret (anyone holding it can read the calendar), so it is not here: a `CalendarURLVault` holds it under `id`.
/// The name is the calendar ID of the events it imports, so Macs that name a source alike share one set of events.
public struct CalendarSource: Codable, Equatable, Identifiable, Sendable {
  public let id: String
  public var name: String
  public var contextID: ContextID

  public init(id: String, name: String, contextID: ContextID) {
    self.id = id
    self.name = name
    self.contextID = contextID
  }
}

/// Reads the text of the calendar at an address. The network lives behind this; tests answer from memory.
public protocol CalendarFetching: Sendable {
  func fetch(_ address: URL) async throws -> String
}

/// Where the secret addresses of the calendar sources are kept, on this Mac only: the app uses the Keychain. An
/// address is never written to the event log, to the list of sources or to a synced file.
@MainActor
public protocol CalendarURLVault: AnyObject {
  func address(of sourceID: String) throws -> URL?
  func keep(_ address: URL, for sourceID: String) throws
  func forget(_ sourceID: String) throws
}

/// A vault that holds addresses in memory only, until the app quits: for a window that was given no Keychain.
@MainActor
public final class InMemoryCalendarURLVault: CalendarURLVault {
  private var addresses: [String: URL] = [:]

  public init() {}

  public func address(of sourceID: String) throws -> URL? { addresses[sourceID] }
  public func keep(_ address: URL, for sourceID: String) throws { addresses[sourceID] = address }
  public func forget(_ sourceID: String) throws { addresses[sourceID] = nil }
}

/// The fetcher of a window that was given no network: every fetch fails.
public struct UnavailableCalendarFetcher: CalendarFetching {
  public struct Unavailable: Error, LocalizedError {
    public var errorDescription: String? { "Fetching a calendar is not available here." }
  }

  public init() {}

  public func fetch(_ address: URL) async throws -> String { throw Unavailable() }
}
