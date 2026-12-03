import LuthorDomain
import LuthorViewModels
import SwiftUI

/// A session of a task on the day grid: a stretch of its day set apart from the rest. Drag it to another time,
/// or choose Set Times… to change it; Remove Session takes it off the day with its minutes.
struct SessionBlockView: View {
  @Environment(\.theme) private var theme
  @Bindable var library: LibraryViewModel
  let slot: SessionSlot
  let hourHeight: CGFloat
  let edit: () -> Void

  var body: some View {
    let task = slot.session.task
    let height = blockHeight(minutes: slot.session.minutes, hourHeight: hourHeight)
    let times = EstimateScale.label(slot.session.minutes)
    HStack(alignment: .top, spacing: 6) {
      Button {
        library.complete(task.id)
      } label: {
        Image(systemName: "circle")
      }
      .buttonStyle(.plain)
      .help("Complete")
      if height < 44 {
        Text("\(task.title)  \(times)")
          .lineLimit(1)
          .truncationMode(.tail)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Text(task.title)
            .lineLimit(1)
          Text("\(times) · session")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 6)
    .compactBlock(height)
    .frame(height: height, alignment: .top)
    .background(theme.block.opacity(0.4), in: .rect(cornerRadius: 5))
    .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.block.opacity(0.8), style: StrokeStyle(dash: [2, 2])))
    .contentShape(.rect)
    .onTapGesture { library.selection = task.id }
    .onDrag {
      library.draggedSessionID = slot.session.id
      library.draggedTaskID = nil
      library.draggedBlockID = nil
      return NSItemProvider(object: Self.payload(slot.session.id) as NSString)
    }
    .contextMenu {
      Button("Set Times…", action: edit)
      Button("Remove Session") { library.removeSession(slot.session.id) }
      Divider()
      DecisionMenuItems(library: library, taskID: task.id)
    }
  }

  /// What a dragged session carries, so a drop on the grid can tell it from a task or a block.
  static func payload(_ id: SessionID) -> String { "session:\(id.rawValue)" }

  /// The session a dropped payload names, if it is one.
  static func sessionID(in payload: String) -> SessionID? {
    payload.hasPrefix("session:") ? SessionID(String(payload.dropFirst("session:".count))) : nil
  }
}

/// Asks when a stretch of a day starts and ends, each with a Now button to fill in the time now. For a task it also
/// has Respect the estimate (on to start with): a new start moves the end to keep the duration, and a new end moves
/// the start. An end that would not be after its start is refused (the time stays as it was).
struct TimesSheet: View {
  @Bindable var library: LibraryViewModel
  let heading: String
  let offersEstimate: Bool
  let apply: (Int, Int) -> Void
  @State private var editor: TimesEditor
  /// Counts the edits refused, so the pickers are drawn again with the times they had.
  @State private var refused = 0
  let close: () -> Void

  init(
    library: LibraryViewModel, heading: String, slot: (start: Int, end: Int), offersEstimate: Bool = false,
    apply: @escaping (Int, Int) -> Void, close: @escaping () -> Void
  ) {
    self.library = library
    self.heading = heading
    self.offersEstimate = offersEstimate
    self.apply = apply
    self.close = close
    _editor = State(
      initialValue: TimesEditor(
        start: slot.start, end: slot.end, respectsEstimate: offersEstimate, limit: library.dayLimit))
  }

  private var isValid: Bool { editor.end > editor.start && editor.end <= library.dayLimit }

  /// A time as a date to pick; an edit goes through the editor, which may refuse it.
  private func time(_ field: TimesField) -> Binding<Date> {
    Binding(
      get: { clockDate(minutes: editor.time(field)) },
      set: { picked in
        let minute = field == .end ? endMinutes(picked, after: editor.start) : minutesOfDay(picked)
        if !editor.set(field, to: minute) { refused += 1 }
      })
  }

  var body: some View {
    Form {
      Text(heading)
        .font(.headline)
      NowTimeRow(library: library, title: "Starts at", time: time(.start))
      NowTimeRow(library: library, title: "Ends at", time: time(.end))
      if offersEstimate {
        Toggle(
          "Respect the estimate: a new time moves the other",
          isOn: Binding(get: { editor.respectsEstimate }, set: { editor.setRespectsEstimate($0) }))
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel, action: close)
        Button("OK") {
          apply(editor.start, editor.end)
          close()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!isValid)
      }
    }
    .id(refused)
    .padding()
    .frame(width: 320)
  }
}

/// One time of a day to pick, with a Now button to fill in the time now.
private struct NowTimeRow: View {
  @Bindable var library: LibraryViewModel
  let title: String
  @Binding var time: Date

  var body: some View {
    HStack {
      DatePicker(title, selection: $time, displayedComponents: .hourAndMinute)
      Button("Now") { time = clockDate(minutes: library.minuteOfDay) }
    }
  }
}

/// Splits a planned task in two: A, the part it keeps, from and to; B, the part cut off, from and to. With Defer
/// ticked B is not put on the day but goes back among the candidates as a task of its own, and its times are off.
/// With Respect the estimate ticked, changing A's start or end leaves A's other end and moves B instead, so the
/// two still add up to the estimate. An end that would not be after its start is refused (the time stays as it was).
struct SplitSheet: View {
  @Bindable var library: LibraryViewModel
  let apply: (SplitTimes, Bool) -> Void
  let close: () -> Void
  @State private var editor: SplitEditor
  @State private var deferred = false
  /// Counts the edits refused, so the pickers are drawn again with the times they had.
  @State private var refused = 0

  init(
    library: LibraryViewModel, editor: SplitEditor, apply: @escaping (SplitTimes, Bool) -> Void,
    close: @escaping () -> Void
  ) {
    self.library = library
    self.apply = apply
    self.close = close
    _editor = State(initialValue: editor)
  }

  private var isValid: Bool {
    let split = editor.times
    return split.aEnd > split.aStart && split.aEnd <= library.dayLimit
      && (deferred || (split.bEnd > split.bStart && split.bEnd <= library.dayLimit))
  }

  /// A time of the split as a date to pick; an edit goes through the editor, which may refuse it, and the picker
  /// then shows the time it had.
  private func time(_ field: SplitField, after start: SplitField? = nil) -> Binding<Date> {
    Binding(
      get: { clockDate(minutes: editor.time(field)) },
      set: { picked in
        let minute = start.map { endMinutes(picked, after: editor.time($0)) } ?? minutesOfDay(picked)
        if !editor.set(field, to: minute) { refused += 1 }
      })
  }

  var body: some View {
    Form {
      Text("Split Off a Session")
        .font(.headline)
      NowTimeRow(library: library, title: "A from", time: time(.aStart))
      NowTimeRow(library: library, title: "A to", time: time(.aEnd, after: .aStart))
      Toggle(
        "Respect the estimate: editing A adjusts B",
        isOn: Binding(get: { editor.respectsEstimate }, set: { editor.setRespectsEstimate($0) })
      )
      .disabled(!editor.canRespectEstimate)
      Toggle("Defer: B goes back to the candidates", isOn: $deferred)
      Group {
        NowTimeRow(library: library, title: "B from", time: time(.bStart))
        NowTimeRow(library: library, title: "B to", time: time(.bEnd, after: .bStart))
      }
      .disabled(deferred)
      HStack {
        Spacer()
        Button("Cancel", role: .cancel, action: close)
        Button("OK") {
          apply(editor.times, deferred)
          close()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!isValid)
      }
    }
    .id(refused)
    .padding()
    .frame(width: 360)
  }
}
