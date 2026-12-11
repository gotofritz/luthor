import Foundation
import LuthorDomain

/// A calendar this Mac subscribes to: a name, and the context its events feed. The address of the calendar is a
/// secret (anyone holding it can read the calendar), so it is not here: a `CalendarURLVault` holds it under `id`.
/// The name is the calendar ID of the events it imports, so Macs that name a source alike share one set of events.
public struct CalendarSource: Codable, Equatable, Identifiable, Sendable {
  public let id: String
  public var name: String
  public var contextID: ContextID
  /// Whether this Mac fetches the calendar again by itself, every `refreshMinutes`. Off to begin with.
  public var autoRefresh: Bool
  /// How many minutes pass between two automatic refreshes.
  public var refreshMinutes: Int

  /// The fewest and the most minutes between two automatic refreshes, and the number a source starts with.
  public static let minimumRefreshMinutes = 5
  public static let maximumRefreshMinutes = 7 * 24 * 60
  public static let defaultRefreshMinutes = 60

  public init(
    id: String, name: String, contextID: ContextID, autoRefresh: Bool = false,
    refreshMinutes: Int = CalendarSource.defaultRefreshMinutes
  ) {
    self.id = id
    self.name = name
    self.contextID = contextID
    self.autoRefresh = autoRefresh
    self.refreshMinutes = refreshMinutes
  }

  /// Reads the list this Mac kept before sources could refresh themselves: the two new fields take their defaults.
  public init(from decoder: any Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    id = try values.decode(String.self, forKey: .id)
    name = try values.decode(String.self, forKey: .name)
    contextID = try values.decode(ContextID.self, forKey: .contextID)
    autoRefresh = try values.decodeIfPresent(Bool.self, forKey: .autoRefresh) ?? false
    refreshMinutes = try values.decodeIfPresent(Int.self, forKey: .refreshMinutes) ?? Self.defaultRefreshMinutes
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
