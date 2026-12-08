import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The Start row of a card: the day the item is held back until, set like Due. Before that day a task is no
/// candidate for Today's plan. Greyed out with today's date until set; picking a day sets it, and the box beside
/// it follows; unticking the box clears it.
struct StartDateRow: View {
  @Bindable var library: LibraryViewModel
  let id: TaskID

  var body: some View {
    HStack {
      Toggle("", isOn: isSet)
        .labelsHidden()
        .frame(width: 18)
      Text("Start")
        .lineLimit(1)
        .frame(width: 78, alignment: .leading)
      DatePicker("Start", selection: day, displayedComponents: .date)
        .labelsHidden()
        .opacity(library.deferUntil(of: id) == nil ? 0.5 : 1)
    }
    .contentShape(.rect)
    .onTapGesture {
      if library.deferUntil(of: id) == nil { library.setDeferUntil(id, to: library.today) }
    }
  }

  private var isSet: Binding<Bool> {
    Binding(
      get: { library.deferUntil(of: id) != nil },
      set: {
        if $0 {
          library.setDeferUntil(id, to: library.today)
        } else {
          library.clearDeferUntil(id)
        }
      })
  }

  private var day: Binding<Date> {
    Binding(
      get: { (library.deferUntil(of: id) ?? library.today).startOfDay ?? Date() },
      set: { picked in
        guard let day = CalendarDate(dayOf: picked) else { return }
        library.setDeferUntil(id, to: day)
      })
  }
}
