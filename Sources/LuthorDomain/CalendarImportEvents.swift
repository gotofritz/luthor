/// An event of a calendar imported into a context: from an `.ics` file or URL, already placed on the user's days.
/// It is identified by its source calendar, its `UID` and, for one occurrence of a repeating event, its
/// `RECURRENCE-ID`; writing it again changes the event with that identity. Times are minutes after midnight, both
/// given or neither (an event of whole days, `end` being its last day).
public struct CalendarEventImported: Equatable, Codable, Sendable {
  /// Names the source the event came from, as the user's setup chose it.
  public let calendarID: String
  public let uid: String
  public let occurrence: String?
  public let contextID: ContextID
  public let title: String
  public let start: CalendarDate
  public let startMinute: Int?
  public let end: CalendarDate
  public let endMinute: Int?

  public init(
    calendarID: String, uid: String, occurrence: String?, contextID: ContextID, title: String, start: CalendarDate,
    startMinute: Int?, end: CalendarDate, endMinute: Int?
  ) {
    self.calendarID = calendarID
    self.uid = uid
    self.occurrence = occurrence
    self.contextID = contextID
    self.title = title
    self.start = start
    self.startMinute = startMinute
    self.end = end
    self.endMinute = endMinute
  }
}

/// Takes an imported event off the days: the user confirmed that the source no longer has it. Ignored for an event
/// that is not there.
public struct CalendarEventRemoved: Equatable, Codable, Sendable {
  public let calendarID: String
  public let uid: String
  public let occurrence: String?

  public init(calendarID: String, uid: String, occurrence: String?) {
    self.calendarID = calendarID
    self.uid = uid
    self.occurrence = occurrence
  }
}
