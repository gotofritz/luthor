import LuthorDomain
import LuthorViewModels
import SwiftUI

/// What the mode of a task is called on its card.
extension TaskMode {
  var title: String {
    switch self {
    case .standalone: "Standalone"
    case .steps: "Steps"
    case .series: "Series"
    }
  }
}

/// The mode of a task, picked on its card on a line of its own (the label above, the segments below, so the card
/// can be as narrow as the others): one piece of work, one job in several parts, or one standing piece of
/// work done many times. Changing it leaves the entries as they are.
struct TaskModePicker: View {
  let library: LibraryViewModel
  let taskID: TaskID

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Mode")
      Picker("Mode", selection: binding) {
        ForEach([TaskMode.standalone, .steps, .series], id: \.self) { mode in
          Text(mode.title).tag(mode)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .help("Standalone: done once. Steps: one job in several parts. Series: a standing job done many times")
    }
  }

  private var binding: Binding<TaskMode> {
    Binding(get: { library.mode(of: taskID) }, set: { library.setMode(taskID, to: $0) })
  }
}

/// The list of a task, headed Steps or History by its mode (Entries for a standalone task that has some): each
/// entry a line of text, with a tick box when it has one and its day and minutes when it has them, a click on the
/// text turning it into a field and a button that deletes it; below, a field adds one. A card that cannot be
/// changed (`canEdit` false) shows the lines alone. Nothing is shown for a standalone task with no entries.
struct CardEntriesView: View {
  let library: LibraryViewModel
  let taskID: TaskID
  let canEdit: Bool
  @State private var draft = ""
  @State private var editing: EntryID?
  @State private var editText = ""
  @FocusState private var isEditing: Bool

  private var mode: TaskMode { library.mode(of: taskID) }
  private var entries: [TaskEntry] { library.entries(of: taskID) }

  private var heading: String {
    switch mode {
    case .standalone: "Entries"
    case .steps: "Steps"
    case .series: "History"
    }
  }

  private var addPrompt: String {
    mode == .steps ? "Add a step" : "Add an entry"
  }

  var body: some View {
    if mode != .standalone || !entries.isEmpty {
      VStack(alignment: .leading, spacing: 6) {
        Text(heading)
          .font(Theme.section)
        ForEach(entries, id: \.id) { entry in
          row(entry)
        }
        if canEdit {
          TextField(addPrompt, text: $draft)
            .textFieldStyle(.roundedBorder)
            .onSubmit(add)
        }
      }
    }
  }

  private func row(_ entry: TaskEntry) -> some View {
    HStack(alignment: .top, spacing: 6) {
      if let isDone = entry.isDone {
        Toggle(
          "Done", isOn: Binding(get: { isDone }, set: { library.setEntry(entry.id, of: taskID, done: $0) })
        )
        .labelsHidden()
        .disabled(!canEdit)
      }
      if canEdit && editing == entry.id {
        TextField("Entry", text: $editText)
          .textFieldStyle(.roundedBorder)
          .focused($isEditing)
          .onSubmit { finishEditing(entry.id) }
          .onChange(of: isEditing) { if !isEditing { finishEditing(entry.id) } }
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Text(entry.text)
            .strikethrough(entry.isDone == true)
            .foregroundStyle(entry.isDone == true ? .secondary : .primary)
          if let detail = detail(of: entry) {
            Text(detail)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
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
  }

  /// The day and minutes of an entry, as "2026-10-19 · 45m"; `nil` when it has neither.
  private func detail(of entry: TaskEntry) -> String? {
    let parts = [entry.date?.isoString, entry.minutes.map(EstimateScale.label)].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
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
