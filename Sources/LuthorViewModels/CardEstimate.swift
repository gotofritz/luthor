/// Where the estimate of a card stands and what it is called. The estimate of a task is the length of each of its
/// blocks, so it stands under the Entries; a project's is its own and stays among its fields.
public enum CardEstimate {
  public enum Placement: Equatable, Sendable {
    /// Directly below the Entries list, or its heading when the list is empty.
    case underEntries
    /// With the other fields of the card.
    case inFields
  }

  public static func placement(forProject isProject: Bool) -> Placement {
    isProject ? .inFields : .underEntries
  }

  public static func label(forProject isProject: Bool) -> String {
    isProject ? "Estimate" : "Each block"
  }
}
