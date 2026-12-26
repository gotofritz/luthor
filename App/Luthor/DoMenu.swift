import LuthorDomain
import LuthorViewModels
import SwiftUI

/// Do in a task's context menu: plan it, or every task selected with it, for today, tomorrow or one of the days up to a
/// week from today.
struct DoMenu: View {
  let library: LibraryViewModel
  let taskID: TaskID

  var body: some View {
    Menu("Do") {
      ForEach(Array(library.doDays.enumerated()), id: \.offset) { offset, day in
        Button(Self.title(of: day, offset: offset)) {
          library.doOn(library.doTodayTargets(for: taskID), day: day)
        }
      }
    }
  }

  /// Today and Tomorrow by name, the other days by weekday and date.
  private static func title(of day: CalendarDate, offset: Int) -> String {
    switch offset {
    case 0: "Today"
    case 1: "Tomorrow"
    default: "\(day.weekday.title) \(day.isoString)"
    }
  }
}
