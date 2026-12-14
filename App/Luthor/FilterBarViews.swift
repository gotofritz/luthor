import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The search box and the buttons that narrow the list on screen: tags, priority, dates and mode. A button opens a
/// list of choices to tick; any of those ticked in one button passes, and the buttons and the text all have to.
/// It does nothing in a view that lists no tasks.
struct FilterBar: View {
  @Bindable var library: LibraryViewModel
  /// The width of the first column of the view, which the search box takes less its margins.
  let firstColumnWidth: Double
  /// What is typed in the box. It reaches the filter after a pause in typing, or on Return, so the lists do not
  /// narrow to each letter as it is typed.
  @State private var typed = ""

  var body: some View {
    HStack(spacing: 8) {
      TextField("Search", text: $typed)
        .textFieldStyle(.roundedBorder)
        .padding(.trailing, typed.isEmpty ? 0 : 22)
        .overlay(alignment: .trailing) {
          if !typed.isEmpty {
            Button {
              typed = ""
              library.filter.text = ""
            } label: {
              Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)
            .help("Clear the search")
          }
        }
        .frame(width: max(firstColumnWidth - 24, 120))
        .onSubmit { library.filter.text = typed }
        .task(id: typed) {
          guard typed != library.filter.text else { return }
          try? await Task.sleep(for: .milliseconds(350))
          guard !Task.isCancelled else { return }
          library.filter.text = typed
        }
        // The filter is dropped from outside (Clear, a chip's cross, another view): empty the box too.
        .onChange(of: library.filter.text) { _, text in
          if text.isEmpty { typed = "" }
        }
        .onAppear { typed = library.filter.text }
        .help("Narrow this list to the tasks and projects whose title or notes contain this text")
      FilterPopoverButton(title: "Tags", ticked: library.filter.tags.count) {
        if library.tags.isEmpty {
          Text("No tags in this context").foregroundStyle(.secondary)
        }
        ForEach(library.tags) { tag in
          FilterChoiceRow(title: tag.name, isOn: library.filter.tags.contains(tag.id)) {
            library.toggleFilterTag(tag.id)
          }
        }
      }
      FilterPopoverButton(title: "Priority", ticked: library.filter.priorities.count) {
        ForEach(LibraryViewModel.priorityRows, id: \.self) { priority in
          FilterChoiceRow(
            title: priority?.title ?? "No priority", isOn: library.filter.priorities.contains(priority)
          ) {
            library.toggleFilterPriority(priority)
          }
        }
      }
      FilterPopoverButton(
        title: "Dates", ticked: library.filter.due.count + (library.filter.plannedOn == nil ? 0 : 1)
      ) {
        Text("Due").font(.caption).foregroundStyle(.secondary)
        ForEach(DueRange.allCases, id: \.self) { range in
          FilterChoiceRow(title: range.title, isOn: library.filter.due.contains(range)) {
            library.toggleFilterDue(range)
          }
        }
        Divider()
        Toggle("Planned for", isOn: plannedOnIsSet)
        if let day = library.filter.plannedOn {
          DatePicker("Planned for", selection: plannedDay(day), displayedComponents: .date)
            .labelsHidden()
        }
      }
      FilterPopoverButton(title: "Mode", ticked: library.filter.modes.count) {
        ForEach(TaskMode.filterRows, id: \.self) { mode in
          FilterChoiceRow(title: mode.title, isOn: library.filter.modes.contains(mode)) {
            library.toggleFilterMode(mode)
          }
        }
      }
    }
    .disabled(!library.canFilter)
  }

  private var plannedOnIsSet: Binding<Bool> {
    Binding(
      get: { library.filter.plannedOn != nil },
      set: { library.filter.plannedOn = $0 ? library.today : nil })
  }

  private func plannedDay(_ day: CalendarDate) -> Binding<Date> {
    Binding(
      get: { day.startOfDay ?? Date() },
      set: { picked in library.filter.plannedOn = CalendarDate(dayOf: picked) ?? day })
  }
}

/// A button that opens a popover with a list of choices. It shows how many are ticked.
private struct FilterPopoverButton<Content: View>: View {
  let title: String
  let ticked: Int
  @ViewBuilder var content: Content
  @State private var isOpen = false

  var body: some View {
    Button {
      isOpen.toggle()
    } label: {
      Label(
        ticked > 0 ? "\(title) (\(ticked))" : title,
        systemImage: ticked > 0 ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
    }
    .popover(isPresented: $isOpen, arrowEdge: .bottom) {
      VStack(alignment: .leading, spacing: 6) {
        content
      }
      .padding(12)
      .frame(minWidth: 180, alignment: .leading)
    }
  }
}

/// One choice of a filter button: a tick box and its name.
private struct FilterChoiceRow: View {
  let title: String
  let isOn: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: isOn ? "checkmark.square.fill" : "square")
        Text(title)
        Spacer(minLength: 0)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}

/// The filter as it is set, one chip for each part with a button that drops it, and one to clear all, so a list
/// that is narrowed says so and an empty one is not taken for a context with no tasks. The search text has no
/// chip: the box shows it.
struct FilterChips: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    HStack(spacing: 6) {
      Text("Filtered:").foregroundStyle(.secondary)
      ForEach(library.tags.filter { library.filter.tags.contains($0.id) }) { tag in
        chip("@\(tag.name)") { library.toggleFilterTag(tag.id) }
      }
      ForEach(LibraryViewModel.priorityRows.filter { library.filter.priorities.contains($0) }, id: \.self) { priority in
        chip(priority?.title ?? "No priority") { library.toggleFilterPriority(priority) }
      }
      ForEach(DueRange.allCases.filter { library.filter.due.contains($0) }, id: \.self) { range in
        chip("Due: \(range.title)") { library.toggleFilterDue(range) }
      }
      ForEach(TaskMode.filterRows.filter { library.filter.modes.contains($0) }, id: \.self) { mode in
        chip("Mode: \(mode.title)") { library.toggleFilterMode(mode) }
      }
      if let day = library.filter.plannedOn {
        chip("Planned \(day.isoString)") { library.filter.plannedOn = nil }
      }
      Button("Clear", action: library.clearFilter)
        .buttonStyle(.link)
      Spacer(minLength: 0)
    }
    .font(.callout)
    .padding(.horizontal, 12)
    .padding(.bottom, 6)
  }

  private func chip(_ title: String, remove: @escaping () -> Void) -> some View {
    HStack(spacing: 4) {
      Text(title)
      Button(action: remove) {
        Image(systemName: "xmark.circle.fill")
      }
      .buttonStyle(.plain)
      .help("Remove this part of the filter")
    }
    .padding(.horizontal, 8)
    .padding(.vertical, 2)
    .background(.quaternary, in: Capsule())
  }
}

extension TaskMode {
  /// The modes in the order the Mode filter lists them, as the card's picker does.
  static let filterRows: [TaskMode] = [.standalone, .steps, .series]
}

extension DueRange {
  var title: String {
    switch self {
    case .overdue: "Overdue"
    case .today: "Today"
    case .nextSevenDays: "Next 7 days"
    case .later: "Later"
    case .noDate: "No date"
    }
  }
}
