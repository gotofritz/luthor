import LuthorDomain
import SwiftUI

/// The time of day after the date of a card row (Due, Planned for): a time picker that is part of the row, greyed
/// out with it until the row has a day. A row with no time of its own shows `fallback`; picking a time sets it,
/// and with it the row's day (today's) if it had none.
struct CardTimeField: View {
  let label: String
  /// The minute after midnight, or `nil` while the row has no time of its own.
  let minute: Int?
  let hasDate: Bool
  var fallback: Int = DueDate.defaultMinute
  let onSet: (Int) -> Void

  var body: some View {
    DatePicker(label, selection: time, displayedComponents: .hourAndMinute)
      .labelsHidden()
      .opacity(hasDate ? 1 : 0.5)
  }

  private var time: Binding<Date> {
    Binding(
      get: { clockDate(minutes: minute ?? fallback) },
      set: { onSet(minutesOfDay($0)) })
  }
}
