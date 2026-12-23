import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The entries list of a task: a Log Done button beside the heading for a task with no repeat rule and a Task finished
/// button for one with a rule, then each entry a line with a tick box when it has one. In front of the text come its
/// day, start and minutes when it has them (an entry with a block shows the block's): the day of an entry that is not
/// ticked and has no block is a button that plans the task for it, and an entry with no day has a calendar icon that
/// asks for one. A click on the text alone turns it into a field, and a button deletes it; the row is highlighted while
/// the pointer is over its block. Below, a field adds one. A card that cannot be changed (`canEdit` false) shows the
/// lines alone, and nothing at all when there are none.
struct CardEntriesView: View {
  let library: LibraryViewModel
  let taskID: TaskID
  let canEdit: Bool
  @State private var draft = ""
  @State private var editing: EntryID?
  @State private var editText = ""
  @State private var choosingDayFor: EntryID?
  @State private var chosenDay = Date()
  @FocusState private var isEditing: Bool

  private var entries: [TaskEntry] { library.entries(of: taskID) }

  var body: some View {
    if canEdit || !entries.isEmpty {
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          Text("Entries")
            .font(Theme.section)
          Spacer()
          if canEdit {
            if library.canLogDone(taskID) {
              Button("Log Done") { library.logDone(taskID) }
                .help("Log that it was done now, as one entry, and keep the task open")
            }
            if library.isRepeating(taskID) {
              Button("Task Finished") { library.finishTask(taskID) }
                .help("Complete the whole task and stop it repeating; the entries not ticked are dropped")
            }
          }
        }
        ForEach(entries, id: \.id) { entry in
          row(entry)
        }
        if canEdit {
          TextField("Add an entry", text: $draft)
            .textFieldStyle(.roundedBorder)
            .onSubmit(add)
        }
      }
    }
  }

  private func row(_ entry: TaskEntry) -> some View {
    let highlighted = library.isHighlighted(entry: entry.id)
    return HStack(alignment: .top, spacing: 6) {
      if let isDone = entry.isDone {
        Toggle(
          "Done", isOn: Binding(get: { isDone }, set: { library.setEntry(entry.id, of: taskID, done: $0) })
        )
        .labelsHidden()
        .disabled(!canEdit)
      }
      details(of: entry)
      if canEdit && editing == entry.id {
        TextField("Entry", text: $editText)
          .textFieldStyle(.roundedBorder)
          .focused($isEditing)
          .onSubmit { finishEditing(entry.id) }
          .onChange(of: isEditing) { if !isEditing { finishEditing(entry.id) } }
      } else {
        textLine(of: entry)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(.rect)
          .onTapGesture {
            guard canEdit else { return }
            editText = entry.text
            editing = entry.id
            isEditing = true
          }
      }
      if canEdit {
        Button {
          library.removeEntry(entry.id, of: taskID)
        } label: {
          Image(systemName: "xmark.circle")
        }
        .buttonStyle(.borderless)
        .help("Delete this entry")
        .accessibilityLabel("Delete entry")
      }
    }
    .padding(.horizontal, 3)
    .background(highlighted ? Color.accentColor.opacity(0.18) : Color.clear, in: .rect(cornerRadius: 4))
    .onHover { library.hover(entry: $0 ? entry.id : nil) }
  }

  /// What comes before an entry's text: its day, start and minutes. They stay in view while the text is edited.
  @ViewBuilder
  private func details(of entry: TaskEntry) -> some View {
    if canEdit && library.canScheduleFromEntry(entry, in: taskID) {
      if let day = entry.date {
        Button(day.isoString) { library.scheduleFromEntry(entry.id, of: taskID, on: day) }
          .buttonStyle(.link)
          .monospacedDigit()
          .help("Put a block for this entry on this day")
      }
      Button {
        chosenDay = entry.date?.startOfDay ?? library.today.startOfDay ?? Date()
        choosingDayFor = entry.id
      } label: {
        Image(systemName: "calendar")
      }
      .buttonStyle(.borderless)
      .help("Choose a day for this entry: the task is planned for it and the entry gets a block")
      .accessibilityLabel("Choose a day")
      .popover(isPresented: choosing(entry.id)) { dayChooser(for: entry) }
      if let times = library.entryTimes(entry) {
        Text(times).monospacedDigit().foregroundStyle(.secondary)
      }
    } else if let detail = library.detail(of: entry, in: taskID) {
      if library.canShowBlock(of: entry, in: taskID) {
        Button(detail) { library.showBlock(of: entry.id, in: taskID) }
          .buttonStyle(.plain)
          .monospacedDigit()
          .foregroundStyle(.secondary)
          .help("Show the block of this entry on the grid")
      } else {
        Text(detail).monospacedDigit().foregroundStyle(.secondary)
      }
    }
  }

  /// The popover of the calendar icon: Today and Tomorrow, which also work while the picker already shows the day,
  /// above the picker for any other day.
  private func dayChooser(for entry: TaskEntry) -> some View {
    VStack {
      HStack {
        Button("Today") { choose(library.today, for: entry) }
        Button("Tomorrow") { choose(library.today.adding(days: 1), for: entry) }
      }
      DatePicker("Day", selection: $chosenDay, displayedComponents: .date)
        .datePickerStyle(.graphical)
        .labelsHidden()
        .onChange(of: chosenDay) {
          if let day = CalendarDate(dayOf: chosenDay) { choose(day, for: entry) }
        }
    }
    .padding()
  }

  private func choose(_ day: CalendarDate, for entry: TaskEntry) {
    library.scheduleFromEntry(entry.id, of: taskID, on: day)
    choosingDayFor = nil
  }

  private func choosing(_ id: EntryID) -> Binding<Bool> {
    Binding(
      get: { choosingDayFor == id },
      set: { if !$0 { choosingDayFor = nil } })
  }

  private func textLine(of entry: TaskEntry) -> Text {
    let done = entry.isDone == true
    return Text(entry.text).strikethrough(done).foregroundColor(done ? .secondary : .primary)
  }

  /// Return, or a click elsewhere, keeps the text; a blank one changes nothing.
  private func finishEditing(_ id: EntryID) {
    guard editing == id else { return }
    editing = nil
    library.updateEntry(id, of: taskID, text: editText)
  }

  private func add() {
    library.addEntry(to: taskID, text: draft)
    draft = ""
  }
}
