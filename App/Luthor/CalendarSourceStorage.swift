import Foundation
import LuthorViewModels
import Security

/// The secret addresses of the calendar sources, in this Mac's Keychain: one generic password for each source, kept
/// off iCloud Keychain, so an address never leaves this Mac.
@MainActor
final class KeychainCalendarURLVault: CalendarURLVault {
  struct Failure: Error, LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
      (SecCopyErrorMessageString(status, nil) as String?) ?? "Keychain error \(status)."
    }
  }

  private let service = "com.gotofritz.luthor.calendar-source"

  private func query(_ sourceID: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: sourceID,
      kSecAttrSynchronizable as String: false,
    ]
  }

  func address(of sourceID: String) throws -> URL? {
    var request = query(sourceID)
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var found: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &found)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess else { throw Failure(status: status) }
    guard let data = found as? Data, let text = String(data: data, encoding: .utf8) else { return nil }
    return URL(string: text)
  }

  func keep(_ address: URL, for sourceID: String) throws {
    var attributes = query(sourceID)
    attributes[kSecValueData as String] = Data(address.absoluteString.utf8)
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    var status = SecItemAdd(attributes as CFDictionary, nil)
    if status == errSecDuplicateItem {
      status = SecItemUpdate(
        query(sourceID) as CFDictionary, [kSecValueData as String: Data(address.absoluteString.utf8)] as CFDictionary)
    }
    guard status == errSecSuccess else { throw Failure(status: status) }
  }

  func forget(_ sourceID: String) throws {
    let status = SecItemDelete(query(sourceID) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
  }
}

/// Fetches a calendar over HTTPS with no cache, cookies or credentials of the Mac. Its errors never carry the
/// address, which is the secret.
struct URLSessionCalendarFetcher: CalendarFetching {
  struct Failure: Error, LocalizedError {
    let errorDescription: String?
  }

  /// A calendar bigger than this is not a calendar of events a person has.
  static let sizeLimit = 20_000_000

  func fetch(_ address: URL) async throws -> String {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    configuration.httpCookieStorage = nil
    configuration.timeoutIntervalForRequest = 30
    let session = URLSession(configuration: configuration)
    defer { session.finishTasksAndInvalidate() }
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(from: address)
    } catch let error as URLError {
      throw Failure(errorDescription: Self.describe(error))
    }
    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
      throw Failure(errorDescription: "The calendar server answered \(http.statusCode).")
    }
    guard data.count <= Self.sizeLimit else { throw Failure(errorDescription: "The calendar is too big.") }
    guard let text = String(data: data, encoding: .utf8) else {
      throw Failure(errorDescription: "The calendar is not text.")
    }
    return text
  }

  /// `URLError.localizedDescription` is free of the address, but its `userInfo` is not; say it in plain words.
  private static func describe(_ error: URLError) -> String {
    switch error.code {
    case .notConnectedToInternet, .networkConnectionLost: "There is no internet connection."
    case .timedOut: "The calendar server did not answer in time."
    case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: "The calendar server could not be reached."
    case .secureConnectionFailed, .serverCertificateUntrusted: "The connection to the calendar server is not secure."
    default: "The calendar could not be fetched (\(error.code.rawValue))."
    }
  }
}
