import Foundation
import LuthorViewModels

/// A calendar fetcher that touches no network: it answers each address with the text or the failure set for it,
/// and remembers the addresses it was asked for.
public final class StubCalendarFetcher: CalendarFetching, @unchecked Sendable {
  public struct Refused: Error, LocalizedError {
    public init() {}
    public var errorDescription: String? { "The server could not be reached." }
  }

  private let lock = NSLock()
  private var answers: [URL: Result<String, Refused>] = [:]
  private var asked: [URL] = []

  public init() {}

  /// What `url` answers from now on.
  public func serve(_ text: String, at url: URL) {
    lock.withLock { answers[url] = .success(text) }
  }

  /// Makes `url` fail from now on.
  public func fail(at url: URL) {
    lock.withLock { answers[url] = .failure(Refused()) }
  }

  /// The addresses fetched so far, in order.
  public var requests: [URL] { lock.withLock { asked } }

  public func fetch(_ url: URL) async throws -> String {
    try lock.withLock {
      asked.append(url)
      guard let answer = answers[url] else { throw Refused() }
      return try answer.get()
    }
  }
}
