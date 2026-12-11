import Foundation
import LuthorDomain

#if canImport(Glibc)
  import Glibc
#elseif canImport(Darwin)
  import Darwin
#endif

/// A line of a log that is not an event; `line` is 1-based.
public struct LogProblem: Equatable, Sendable, Codable {
  public let file: String
  public let line: Int

  public init(file: String, line: Int) {
    self.file = file
    self.line = line
  }
}

/// What a log holds: the events that could be read, and the lines that could not.
public struct LogReading: Sendable {
  public var events: [EventEnvelope] = []
  public var problems: [LogProblem] = []
  /// Where this reading ended, for `EventLog.readIncrement(since:)`; `nil` for a log that cannot read on from it.
  public var cursor: LogCursor?

  public init(events: [EventEnvelope] = [], problems: [LogProblem] = [], cursor: LogCursor? = nil) {
    self.events = events
    self.problems = problems
    self.cursor = cursor
  }
}

public enum EventLogError: Error, Equatable {
  /// The 1-based line could not be decoded as an event.
  case unreadableLine(Int)
  case ioFailure(String)
}

/// Encodes one event as one line of JSON:
/// `{"data":{…},"device":"…","id":"…","lamport":1,"type":"TaskCaptured"}`, with `"at":"2026-12-09T11:37:01Z"`
/// first when the event carries the time it was written.
public enum EventLine {
  public static func encode(_ event: EventEnvelope) throws(EventLogError) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    do {
      if let line = String(bytes: try encoder.encode(EventLineDTO(event)), encoding: .utf8) { return line }
    } catch {
      throw .ioFailure("cannot encode event \(event.id.rawValue): \(error)")
    }
    throw .ioFailure("cannot encode event \(event.id.rawValue) as UTF-8")
  }

  /// The highest Lamport counter a line may carry. A hostile or corrupt value near `UInt64.max` would trap the
  /// `+ 1` that gives the next event its counter, so a line above this is damaged, as one that is not JSON.
  public static let maxLamport: UInt64 = 1 << 53

  /// Every event type this build understands, as written in the `type` field. The frozen event format: a type
  /// is only ever added to this list, never renamed or removed.
  public static var knownTypes: [String] { EventTypeRegistry.entries.map(\.name) }

  /// The `type` of a well-formed line, for naming it in a message; `nil` if the line has none.
  public static func typeName(ofLine line: String) -> String? {
    (try? JSONDecoder().decode(EventTypeProbe.self, from: Data(line.utf8)))?.type
  }

  /// The `type` the log writes for an event, for naming it in a message; "unknown" for a payload with no row.
  public static func typeName(of payload: EventPayload) -> String {
    EventTypeRegistry.entry(for: payload)?.name ?? "unknown"
  }

  /// Whether a well-formed line is of a type this build has retired, not one a newer build wrote.
  public static func isRetired(_ line: String) -> Bool {
    typeName(ofLine: line).map(EventTypeRegistry.retiredNames.contains) ?? false
  }

  /// Throws `unreadableLine(0)`; callers that know the line number replace it. Also throws for an event of a
  /// type this build does not know; `decodeIfKnown` is the reader that skips those.
  public static func decode(_ line: String) throws(EventLogError) -> EventEnvelope {
    do {
      return try JSONDecoder().decode(EventLineDTO.self, from: Data(line.utf8)).event
    } catch {
      throw .unreadableLine(0)
    }
  }

  /// Like `decode`, but `nil` for a well-formed line whose `type` this build does not know, written by a newer
  /// build, or a known type holding an enum value this build does not know (`UnknownValueError`). The caller
  /// skips it and leaves it in the log. A line that is not JSON, or lacks a `type`, still
  /// throws `unreadableLine(0)`.
  public static func decodeIfKnown(_ line: String) throws(EventLogError) -> EventEnvelope? {
    let probe: EventTypeProbe
    let decoder = JSONDecoder()
    do {
      probe = try decoder.decode(EventTypeProbe.self, from: Data(line.utf8))
    } catch {
      throw .unreadableLine(0)
    }
    guard EventTypeRegistry.entry(named: probe.type) != nil else { return nil }
    do {
      return try decoder.decode(EventLineDTO.self, from: Data(line.utf8)).event
    } catch is UnknownValueError {
      return nil
    } catch {
      throw .unreadableLine(0)
    }
  }
}

/// Just the `type` of a line, to tell an unknown event from a damaged line.
private struct EventTypeProbe: Decodable {
  let type: String
}

/// The on-disk shape of one event line.
private struct EventLineDTO: Codable {
  let event: EventEnvelope

  init(_ event: EventEnvelope) {
    self.event = event
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: EventLineKey.self)
    let name = try container.decode(String.self, forKey: .type)
    guard let entry = EventTypeRegistry.entry(named: name) else {
      throw DecodingError.dataCorruptedError(
        forKey: .type, in: container, debugDescription: "unknown event type: \(name)")
    }
    let payload = try entry.decode(container)
    let lamport = try container.decode(UInt64.self, forKey: .lamport)
    guard lamport <= EventLine.maxLamport else {
      throw DecodingError.dataCorruptedError(
        forKey: .lamport, in: container, debugDescription: "lamport above \(EventLine.maxLamport)")
    }
    var writtenAt: Timestamp?
    if let text = try container.decodeIfPresent(String.self, forKey: .writtenAt) {
      guard let parsed = TimestampText.timestamp(from: text) else {
        throw DecodingError.dataCorruptedError(
          forKey: .writtenAt, in: container, debugDescription: "not a time written as 2026-12-09T11:37:01Z: \(text)")
      }
      writtenAt = parsed
    }
    event = EventEnvelope(
      id: try container.decode(EventID.self, forKey: .id),
      deviceID: try container.decode(DeviceID.self, forKey: .device),
      lamport: lamport,
      payload: payload,
      writtenAt: writtenAt
    )
  }

  func encode(to encoder: any Encoder) throws {
    guard let entry = EventTypeRegistry.entry(for: event.payload) else {
      throw EncodingError.invalidValue(
        event.payload, EncodingError.Context(codingPath: [], debugDescription: "event type not registered"))
    }
    var container = encoder.container(keyedBy: EventLineKey.self)
    if let writtenAt = event.writtenAt {
      guard let text = TimestampText.text(of: writtenAt) else {
        throw EncodingError.invalidValue(
          writtenAt, EncodingError.Context(codingPath: [], debugDescription: "time outside the years 1 to 9999"))
      }
      try container.encode(text, forKey: .writtenAt)
    }
    try container.encode(event.id, forKey: .id)
    try container.encode(event.deviceID, forKey: .device)
    try container.encode(event.lamport, forKey: .lamport)
    try container.encode(entry.name, forKey: .type)
    try container.encode(event.payload.data, forKey: .data)
  }
}

/// The canonical event log: one JSON object per line, append-only.
public struct JSONLinesEventLog: Sendable {
  public let fileURL: URL
  /// The most bytes of this file a read takes in at once; a larger file is an error, not a memory exhaustion.
  public let maxBytes: Int
  /// When set, a line whose device it refuses is damaged: the shared folder's file of one device may only hold
  /// that device's events.
  var acceptsDevice: (@Sendable (DeviceID) -> Bool)?

  public static let defaultMaxBytes = 512 * 1024 * 1024

  public init(fileURL: URL, maxBytes: Int = JSONLinesEventLog.defaultMaxBytes) {
    self.fileURL = fileURL
    self.maxBytes = maxBytes
  }

  /// All events in file order, except those of a type this build does not know (a newer build wrote them);
  /// they stay in the file untouched. A missing file is an empty log.
  public func readAll() throws(EventLogError) -> [EventEnvelope] {
    try readAll(skippingIncompleteTail: false)
  }

  /// All events in file order. A missing file is an empty log.
  ///
  /// With `skippingIncompleteTail`, a last line that has no newline yet and cannot be decoded is left out
  /// instead of being an error: another device's file whose sync is still in progress.
  public func readAll(skippingIncompleteTail: Bool) throws(EventLogError) -> [EventEnvelope] {
    let reading = try readReportingProblems(skippingIncompleteTail: skippingIncompleteTail)
    if let first = reading.problems.first { throw .unreadableLine(first.line) }
    return reading.events
  }

  /// Appends the events in one `write`, with `O_APPEND`, so existing bytes are never rewritten. If the file
  /// does not end in a newline (a write cut short), the first event starts on a fresh line, so a torn
  /// fragment never swallows it. The write is flushed to disk before returning.
  public func append(_ events: [EventEnvelope]) throws(EventLogError) {
    guard !events.isEmpty else { return }
    var text = ""
    for event in events {
      text += try EventLine.encode(event) + "\n"
    }
    try Self.appendBytes(Data(text.utf8), to: fileURL, startingOnAFreshLine: true)
  }
}
