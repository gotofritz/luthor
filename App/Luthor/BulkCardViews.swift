import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The card of several tasks selected together. A field shows its value only where all of them agree, and is
/// greyed where they differ; setting any field applies it to every task, as one step to undo.
struct BulkCardColumn: View {
  @Bindable var library: LibraryViewModel
  let summary: BulkSummary

  @Environment(\.theme) private var theme
  @State private var tagText = ""
  @State private var noteText = ""
  @State private var confirmingDelete = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("\(summary.count) tasks")
          .font(.title3)
        projectPicker
        modePicker
        tagFields
        priorityButtons
        EstimateSlider(estimate: shared(summary.estimate)) { library.applyBulk(BulkEdit(estimate: .set($0))) }
          .opacity(summary.estimate == .mixed ? 0.5 : 1)
        dueFields
        scheduledFields
        RepeatEditor(rule: repeatBinding, hasDue: shared(summary.due) != nil)
          .opacity(summary.repeatRule == .mixed ? 0.5 : 1)
        notesFields
        Divider()
        actions
      }
      .padding(12)
    }
    .frame(width: 300)
  }

  /// The value all the tasks have, `nil` where they differ or none has one.
  private func shared<Value>(_ common: Common<Value?>) -> Value? {
    if case .same(let value) = common { return value }
    return nil
  }

  private var projectPicker: some View {
    let binding = Binding<TaskID?>(
      get: { shared(summary.project) },
      set: { library.applyBulk(BulkEdit(project: .set($0))) })
    return Picker("Project", selection: binding) {
      if summary.project == .mixed { Text("Mixed").tag(TaskID?.none) } else { Text("None").tag(TaskID?.none) }
      ForEach(library.projectOutline()) { entry in
        Text(String(repeating: "  ", count: entry.depth) + entry.title).tag(TaskID?.some(entry.id))
      }
    }
    .opacity(summary.project == .mixed ? 0.5 : 1)
  }

  /// The mode of the tasks, greyed where they differ; picking one gives it to every task.
  private var modePicker: some View {
    let binding = Binding<TaskMode?>(
      get: {
        if case .same(let mode) = summary.mode { return mode }
        return nil
      },
      set: { if let mode = $0 { library.applyBulk(BulkEdit(mode: .set(mode))) } })
    return VStack(alignment: .leading, spacing: 4) {
      Text("Mode")
      Picker("Mode", selection: binding) {
        ForEach([TaskMode.standalone, .steps, .series], id: \.self) { mode in
          Text(mode.title).tag(TaskMode?.some(mode))
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .opacity(summary.mode == .mixed ? 0.5 : 1)
      .help("Standalone: done once. Steps: one job in several parts. Series: a standing job done many times")
    }
  }

  /// The tags all carry, each with a button that takes it off every task; the ones only some carry, greyed, that
  /// a click puts on all; and a field that puts a tag on all.
  private var tagFields: some View {
    VStack(alignment: .leading, spacing: 6) {
      ForEach(summary.commonTags) { tag in
        Button {
          library.untagSelected(tag.id)
        } label: {
          Label(tag.name, systemImage: "xmark.circle.fill")
        }
        .buttonStyle(.borderless)
        .help("Take \(tag.name) off every task")
      }
      ForEach(summary.partialTags) { tag in
        Button {
          library.tagSelected(named: tag.name)
        } label: {
          Label(tag.name, systemImage: "plus.circle")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help("Only some tasks carry \(tag.name): put it on all")
      }
      HStack(spacing: 6) {
        Image(systemName: "tag")
          .foregroundStyle(.secondary)
        TextField("Add a tag", text: $tagText)
          .textFieldStyle(.roundedBorder)
          .onSubmit {
            library.tagSelected(named: tagText)
            tagText = ""
          }
      }
    }
  }

  private var priorityButtons: some View {
    HStack(spacing: 4) {
      ForEach(Priority.allCases, id: \.self) { option in
        let selected = shared(summary.priority) == option
        Button {
          library.applyBulk(BulkEdit(priority: .set(selected ? nil : option)))
        } label: {
          Image(systemName: option.symbol)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .foregroundStyle(selected ? Color.white : Color.secondary)
            .background(selected ? theme.fill : Color.secondary.opacity(0.12), in: .rect(cornerRadius: 5))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(option.title)
        .accessibilityLabel(option.title)
      }
    }
    .opacity(summary.priority == .mixed ? 0.5 : 1)
  }

  private var dueFields: some View {
    let due = shared(summary.due)
    let day = Binding<Date>(
      get: { (due?.date ?? library.today).startOfDay ?? Date() },
      set: { picked in
        guard let date = CalendarDate(dayOf: picked) else { return }
        library.applyBulk(BulkEdit(due: .set(DueDate(date: date, isHard: due?.isHard ?? false))))
      })
    return HStack {
      Toggle(
        "",
        isOn: Binding(
          get: { due != nil },
          set: { isOn in
            let value = isOn ? DueDate(date: library.today, isHard: false) : nil
            library.applyBulk(BulkEdit(due: .set(value)))
          })
      )
      .labelsHidden()
      DatePicker("Due", selection: day, displayedComponents: .date)
        .opacity(due == nil ? 0.5 : 1)
    }
  }

  private var scheduledFields: some View {
    let planned = shared(summary.scheduled)
    let day = Binding<Date>(
      get: { (planned ?? library.today).startOfDay ?? Date() },
      set: { picked in
        guard let date = CalendarDate(dayOf: picked) else { return }
        library.applyBulk(BulkEdit(scheduled: .set(date)))
      })
    return HStack {
      Toggle(
        "",
        isOn: Binding(
          get: { planned != nil },
          set: { isOn in library.applyBulk(BulkEdit(scheduled: .set(isOn ? library.today : nil))) })
      )
      .labelsHidden()
      DatePicker("Planned for", selection: day, displayedComponents: .date)
        .opacity(planned == nil ? 0.5 : 1)
    }
  }

  private var repeatBinding: Binding<RepeatRule?> {
    Binding(
      get: { shared(summary.repeatRule) },
      set: { library.applyBulk(BulkEdit(repeatRule: .set($0))) })
  }

  /// The notes every task has, when they agree, and a field that adds a note to each task.
  private var notesFields: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Notes")
        .font(Theme.section)
      if summary.notes == .mixed {
        Text("The notes differ")
          .foregroundStyle(.secondary)
      } else {
        ForEach(Array(NoteBullets.bullets(in: shared(summary.notes)).enumerated()), id: \.offset) { _, bullet in
          Text("• " + bullet)
        }
      }
      TextField("Add a note to every task", text: $noteText, axis: .vertical)
        .textFieldStyle(.roundedBorder)
        .lineLimit(1...5)
        .onSubmit {
          library.applyBulk(BulkEdit(addNote: noteText))
          noteText = ""
        }
    }
  }

  private var actions: some View {
    HStack {
      Button("Drop") { library.dropSelectedTasks() }
      Button("Delete…", role: .destructive) { confirmingDelete = true }
    }
    .confirmationDialog("Delete \(summary.count) tasks for good?", isPresented: $confirmingDelete) {
      Button("Delete", role: .destructive) { library.deleteSelectedTasks() }
    }
  }
}
