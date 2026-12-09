import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The columns of the settings view: families of settings in the first, then the individual settings
/// of the one picked (for Contexts, the list of contexts and the settings of the one picked). Global settings are the built-in defaults every context falls back to;
/// Contexts lists every context, and the one picked has overrides of its own, which fall back to the global value
/// when cleared.
struct SettingsColumnsView: View {
  @Bindable var library: LibraryViewModel
  @State private var group = SettingsGroup.global

  var body: some View {
    HStack(spacing: 0) {
      SettingsGroupColumn(selected: $group)
      Divider()
      switch group {
      case .global:
        GlobalSettingsColumn(library: library)
      case .contexts:
        ContextListColumn(library: library)
        Divider()
        ContextSettingsColumn(library: library, contextID: library.contextEdited)
      case .tips: TipsSettingsColumn(library: library)
      case .thisMac: ThisMacSettingsColumn(library: library)
      }
    }
    // Edit Context… in the context switcher opens the settings view on the context picked.
    .onChange(of: library.contextBeingEdited, initial: true) { _, picked in
      if picked != nil { group = .contexts }
    }
  }
}

/// A family of settings, as the first column of the settings view lists it.
private enum SettingsGroup: Hashable, CaseIterable {
  case global, contexts, tips, thisMac

  var title: String {
    switch self {
    case .global: "Global"
    case .contexts: "Contexts"
    case .tips: "Tips"
    case .thisMac: "This Mac"
    }
  }

  var symbol: String {
    switch self {
    case .global: "globe"
    case .contexts: "square.stack"
    case .tips: "lightbulb"
    case .thisMac: "desktopcomputer"
    }
  }
}

private struct SettingsGroupColumn: View {
  @Binding var selected: SettingsGroup

  var body: some View {
    List(selection: $selected) {
      ForEach(SettingsGroup.allCases, id: \.self) { group in
        Label(group.title, systemImage: group.symbol).tag(group)
      }
    }
    .frame(width: 160)
  }
}

/// The settings every context falls back to, unless it overrides them.
private struct GlobalSettingsColumn: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    Form {
      Section("Planning") {
        Stepper(
          "Default estimate: \(library.globalSettings.defaultEstimateMinutes)m",
          value: estimateBinding, in: 0...240, step: 5)
      }
      Section("New projects") {
        Picker("Priority", selection: projectPriorityBinding) {
          Text("None").tag(Priority?.none)
          ForEach(Priority.allCases, id: \.self) { priority in
            Label(priority.title, systemImage: priority.symbol).tag(Priority?.some(priority))
          }
        }
        Picker("Estimate", selection: projectEstimateBinding) {
          Text("None").tag(Int?.none)
          ForEach(projectEstimateChoices, id: \.self) { minutes in
            Text(EstimateScale.label(minutes)).tag(Int?.some(minutes))
          }
        }
      }
      Section("Day") {
        Stepper(
          "Day starts at: \(clockText(library.globalSettings.dayStart))",
          value: dayStartBinding, in: 0...(24 * 60 - 15), step: 15)
        Stepper(
          "Day changes at: \(clockText(library.globalSettings.dayChangesAt))",
          value: dayChangesBinding, in: 0...Settings.latestDayChangesAt, step: 15)
      }
      Section("Calendar import") {
        Stepper(
          "Furthest calendar import: \(library.globalSettings.maxCalendarFutureMonths) months",
          value: maxCalendarFutureBinding, in: 1...Settings.maxCalendarFutureMonthsLimit)
      }
      Section("Project review") {
        Picker("Review projects", selection: reviewDefaultBinding) {
          ForEach(ReviewInterval.options(including: library.reviewDefault), id: \.self) { interval in
            Text(interval.title).tag(interval)
          }
        }
      }
      GlobalAccentSection(library: library)
      Section("Contexts") {
        Picker("Default context", selection: defaultContextBinding) {
          ForEach(library.contexts, id: \.id) { context in
            Text(context.name).tag(context.id)
          }
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 320)
  }

  private var estimateBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.defaultEstimateMinutes },
      set: { library.changeGlobalSetting(.defaultEstimateMinutes, to: String($0)) })
  }

  private var dayStartBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.dayStart },
      set: { library.changeGlobalDayStart($0) })
  }

  /// The priority and estimate a new top-level project starts with; the tasks in it start with the same.
  private var projectPriorityBinding: Binding<Priority?> {
    Binding(
      get: { library.globalSettings.defaultProjectPriority },
      set: { library.changeGlobalSetting(.defaultProjectPriority, to: $0?.rawValue) })
  }

  private var projectEstimateBinding: Binding<Int?> {
    Binding(
      get: { library.globalSettings.defaultProjectEstimate },
      set: { library.changeGlobalSetting(.defaultProjectEstimateMinutes, to: $0.map(String.init)) })
  }

  /// The estimates the picker offers, in minutes, and the one set if it is none of them.
  private var projectEstimateChoices: [Int] {
    let chosen = library.globalSettings.defaultProjectEstimate.map { [$0] } ?? []
    return Set([5, 15, 30, 60, 120, 240] + chosen).sorted()
  }

  private var dayChangesBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.dayChangesAt },
      set: { library.changeGlobalDayChangesAt($0) })
  }

  private var maxCalendarFutureBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.maxCalendarFutureMonths },
      set: { library.changeGlobalMaxCalendarFutureMonths($0) })
  }

  private var reviewDefaultBinding: Binding<ReviewInterval> {
    Binding(get: { library.reviewDefault }, set: { library.setReviewDefault($0) })
  }

  private var defaultContextBinding: Binding<ContextID> {
    Binding(get: { library.defaultContextID }, set: { library.setDefaultContext($0) })
  }
}

/// Every context, to pick the one whose settings the next column shows. Each row carries the context's accent.
/// A plus button as the last row, right under the last context like the one that ends a column of tasks, adds a
/// context, asking for its name.
private struct ContextListColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var isAdding = false
  @State private var name = ""

  var body: some View {
    List(selection: picked) {
      ForEach(library.contexts, id: \.id) { context in
        Label {
          Text(context.name)
        } icon: {
          Rectangle()
            .fill(library.settings(of: context.id).themeAccent.fill)
            .frame(width: 12, height: 12)
        }
        .tag(context.id)
      }
      Button {
        name = ""
        isAdding = true
      } label: {
        Image(systemName: "plus")
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .buttonStyle(.borderless)
      .help("Add a context")
      .accessibilityLabel("Add context")
    }
    .frame(width: 160)
    .alert("New Context", isPresented: $isAdding) {
      TextField("Name", text: $name)
      Button("Create") { library.addContextInSettings(named: name) }
      Button("Cancel", role: .cancel) {}
    }
  }

  private var picked: Binding<ContextID?> {
    Binding(
      get: { library.contextEdited },
      set: { if let contextID = $0 { library.editContext(contextID) } })
  }
}

/// Overrides for one context; off follows the global value.
private struct ContextSettingsColumn: View {
  @Bindable var library: LibraryViewModel
  let contextID: ContextID
  @State private var confirmingDelete = false

  var body: some View {
    Form {
      Section(contextName) {
        Text("Overrides for this context; off follows the global value.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      ContextAccentSection(library: library, contextID: contextID)
      Section {
        Button("Delete Context…", role: .destructive) { confirmingDelete = true }
          .disabled(library.contexts.count < 2)
      }
    }
    .formStyle(.grouped)
    .frame(width: 320)
    .confirmationDialog("Delete the context “\(contextName)”?", isPresented: $confirmingDelete) {
      Button("Delete Context", role: .destructive) { library.deleteContext(contextID) }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("All its tasks, projects and tags are deleted too. This cannot be undone.")
    }
  }

  private var contextName: String {
    library.contexts.first { $0.id == contextID }?.name ?? ""
  }
}

extension Weekday {
  /// The weekday's name, as the settings view shows it.
  var title: String {
    switch self {
    case .monday: "Monday"
    case .tuesday: "Tuesday"
    case .wednesday: "Wednesday"
    case .thursday: "Thursday"
    case .friday: "Friday"
    case .saturday: "Saturday"
    case .sunday: "Sunday"
    }
  }
}
