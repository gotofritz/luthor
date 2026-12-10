import LuthorDomain
import LuthorViewModels
import SwiftUI

/// Sets the times of a planned task, and can split it into steps. Starts at and Ends at each have a Now button to fill
/// in the time now, and Previous Task and Next Task buttons that take the end of the task or block before it and the
/// start of the one after (off where there is none). Keep Original Duration (on to start with) moves the other end
/// when one is changed. Split into Steps makes the task two steps, each with a block, the second with its own times,
/// taking the time of the first; with Defer ticked the second step gets no block. Unticking Split into Steps keeps
/// what was set for the second step until the sheet closes. A time that would end a task before it starts is refused (the time stays as
/// it was).
struct TimesSheet: View {
  @Bindable var library: LibraryViewModel
  let neighbours: DayNeighbours
  let apply: (TimesForm) -> Void
  @State private var form: TimesForm
  /// Counts the edits refused, so the pickers are drawn again with the times they had.
  @State private var refused = 0
  let close: () -> Void

  init(
    library: LibraryViewModel, form: TimesForm, neighbours: DayNeighbours, apply: @escaping (TimesForm) -> Void,
    close: @escaping () -> Void
  ) {
    self.library = library
    self.neighbours = neighbours
    self.apply = apply
    self.close = close
    _form = State(initialValue: form)
  }

  /// A time of the form as a date to pick; an edit goes through the form, which may refuse it, and the picker
  /// then shows the time it had.
  private func time(_ field: SplitField) -> Binding<Date> {
    Binding(
      get: { clockDate(minutes: form.time(field)) },
      set: { picked in
        if !form.setClock(field, toMinuteOfDay: minutesOfDay(picked)) { refused += 1 }
      })
  }

  var body: some View {
    Form {
      Text("Edit Times")
        .font(.headline)
      TimeRow(
        library: library, title: "Starts at", time: time(.aStart), neighbourTitle: "Previous Task",
        neighbour: neighbours.previousEnd)
      TimeRow(
        library: library, title: "Ends at", time: time(.aEnd), neighbourTitle: "Next Task",
        neighbour: neighbours.nextStart)
      Toggle(
        "Keep original duration",
        isOn: Binding(
          get: { form.keepsDuration },
          set: {
            form.setKeepsDuration($0)
            library.setRespectsEstimate($0)
          })
      )
      .disabled(!form.canKeepDuration)
      Toggle("Split into steps", isOn: Binding(get: { form.splits }, set: { form.setSplits($0) }))
      if form.splits {
        Toggle("Defer: the second step gets no block", isOn: $form.deferred)
        Group {
          TimeRow(library: library, title: "Second step from", time: time(.bStart))
          TimeRow(library: library, title: "Second step to", time: time(.bEnd))
        }
        .disabled(form.deferred)
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel, action: close)
        Button("OK") {
          apply(form)
          close()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!form.isValid)
      }
    }
    .id(refused)
    .padding()
    .frame(width: 440)
  }
}

/// One time of a day to pick, with a Now button to fill in the time now (only on today's calendar: it is hidden, but
/// keeps its place, on any other day) and, if given a title, a button that fills in `neighbour`, a time of the task or block next to it on the calendar (off when there is none).
struct TimeRow: View {
  @Bindable var library: LibraryViewModel
  let title: String
  @Binding var time: Date
  var neighbourTitle: String?
  var neighbour: Int?

  /// The longest title of the buttons that take a neighbour's time, which sets the width of both.
  private static let widestNeighbourTitle = "Previous Task"

  var body: some View {
    HStack {
      DatePicker(title, selection: $time, displayedComponents: .hourAndMinute)
      Button("Now") { time = clockDate(minutes: library.minuteOfDay) }
        .opacity(library.planDate == library.today ? 1 : 0)
        .disabled(library.planDate != library.today)
      if let neighbourTitle {
        Button {
          if let neighbour { time = clockDate(minutes: neighbour) }
        } label: {
          // Both neighbour buttons are as wide as the longer title, with their own title centred.
          ZStack {
            Text(Self.widestNeighbourTitle).hidden()
            Text(neighbourTitle)
          }
        }
        .disabled(neighbour == nil)
      }
    }
  }
}
