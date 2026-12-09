import SwiftUI

/// The time of day beside the date of a card row (Due, Planned for): a box that turns it on and a time picker
/// that follows it, greyed out while it is off. Ticking the box sets `fallback`, the time the picker shows
/// until one is picked; unticking it clears the time. Nothing shows while the row has no date, as a time needs
/// one to go with.
struct CardTimeField: View {
  let label: String
  /// The minute after midnight, or `nil` while there is no time.
  let minute: Int?
  let hasDate: Bool
  var fallback: Int = 9 * 60
  let onSet: (Int?) -> Void

  var body: some View {
    if hasDate {
      HStack(spacing: 4) {
        Toggle("", isOn: isOn)
          .labelsHidden()
          .help("\(label) time")
        DatePicker(label, selection: time, displayedComponents: .hourAndMinute)
          .labelsHidden()
          .opacity(minute == nil ? 0.5 : 1)
          .disabled(minute == nil)
      }
      .fixedSize()
    }
  }

  private var isOn: Binding<Bool> {
    Binding(get: { minute != nil }, set: { onSet($0 ? fallback : nil) })
  }

  private var time: Binding<Date> {
    Binding(
      get: { clockDate(minutes: minute ?? fallback) },
      set: { onSet(minutesOfDay($0)) })
  }
}
