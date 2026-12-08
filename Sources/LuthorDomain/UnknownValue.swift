/// Thrown when a closed enum in an event holds a value this build does not know, as a newer build may write.
/// The log reader treats the event like one of an unknown type: skipped, and left in the file.
public struct UnknownValueError: Error, Equatable, Sendable {
  public let value: String

  public init(value: String) {
    self.value = value
  }
}

extension RawRepresentable where RawValue == String {
  /// Decodes a string-backed enum, throwing `UnknownValueError` for a string that is none of its cases and the
  /// usual `DecodingError` for anything that is not a string.
  static func decodeKnown(from decoder: any Decoder) throws -> Self {
    let raw = try decoder.singleValueContainer().decode(String.self)
    guard let value = Self(rawValue: raw) else { throw UnknownValueError(value: raw) }
    return value
  }
}
