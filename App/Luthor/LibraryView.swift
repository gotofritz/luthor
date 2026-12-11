import AppKit
import Foundation
import LuthorDomain
import LuthorStore
import LuthorViewModels
import SwiftUI

/// The window: the navigation rail on the left; on the right a bar with the search box and the context
/// switcher, the capture field and the columns of the view picked. The capture field keeps the focus: Return
/// captures into the inbox, ↑ and ↓ select one of its tasks, ⌘Return completes it. It is shown in the inbox only,
/// where it takes the space it needs; the projects have a plus button on each column that adds to it.
struct LibraryView: View {
  @Bindable var library: LibraryViewModel
  let configuration: LuthorConfiguration
  @FocusState private var captureFocused: Bool
  /// The width of the first column of the browser, which the search box in the bar above matches.
  @State private var firstColumnWidth = 220.0
  @Environment(\.theme) private var theme
  @Environment(StorageController.self) private var storage
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    HStack(spacing: 0) {
      NavigationRailView(library: library)
      VStack(spacing: 0) {
        header
        topBar
        if library.hasFilterChips {
          FilterChips(library: library)
        }
        Divider()
        if library.section == .inbox {
          captureField
        }
        if let message = library.errorMessage {
          Text(message)
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding([.horizontal, .bottom], 12)
        }
        if let message = storage.folderWarning {
          Text(message)
            .foregroundStyle(.orange)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding([.horizontal, .bottom], 12)
        }
        if let message = library.logProblemsMessage {
          HStack {
            Text(message)
            Spacer()
            Button("Repair Log") { library.repairLog() }
          }
          .foregroundStyle(.orange)
          .padding([.horizontal, .bottom], 12)
        }
        Divider()
        ColumnBrowserView(library: library)
      }
      .onPreferenceChange(ColumnWidthsKey.self) { widths in
        if let first = widths.first { firstColumnWidth = first }
      }
    }
    .navigationTitle("Luthor | \(title)")
    .sheet(isPresented: isDelegating) {
      DelegateSheet(library: library)
    }
    .defaultFocus($captureFocused, true)
    .onAppear { captureFocused = true }
    // Today's tip is picked when the app starts and whenever it becomes the active app, if none was picked today.
    .onChange(of: scenePhase, initial: true) { if scenePhase == .active { library.showTodaysTip() } }
    // On a Mac the scene phase can stay `.active` while the app is in the background, so a window left open
    // overnight would get no tip when brought to the front: the app's own activation is watched as well.
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      library.showTodaysTip()
    }
    // Clicking a row or its checkbox would take the focus; hand it back to the capture field.
    // Several tasks picked together leave `selection` empty; the list keeps the focus, or a shift-click or
    // command-click after the first would land on a list that has lost it.
    .onChange(of: library.selection) { if !library.isBulkSelection { captureFocused = true } }
    .onChange(of: library.tasks) { captureFocused = true }
    .onChange(of: library.sidebarSelection) { captureFocused = true }
    .onChange(of: library.section) { captureFocused = true }
    .task(id: "\(configuration.location) \(scenePhase == .active)") {
      await watchLog(every: scenePhase == .active ? .seconds(1) : .seconds(10))
    }
    // Calendars ticked "Refresh automatically" are fetched when their minutes have passed; the library works out
    // which are due, so this only looks once a minute (the first time at once, for a start-up refresh).
    .task {
      while !Task.isCancelled {
        await library.refreshDueCalendars()
        try? await Task.sleep(for: .seconds(60))
      }
    }
  }

  /// The context's name in small spaced capitals, the view shown in large heavy type and a rule in the
  /// context's accent, on the logo's sky, so the window says at a glance which context it is.
  private var header: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .bottom, spacing: 16) {
        VStack(alignment: .leading, spacing: 2) {
          Text(currentContextName.uppercased())
            .font(Theme.label)
            .tracking(1.5)
            .foregroundStyle(.white.opacity(0.7))
          Text(title)
            .font(Theme.display)
            .tracking(-0.5)
            .lineLimit(1)
            .foregroundStyle(.white)
        }
        .layoutPriority(1)
        if let tip = library.headerTip {
          HeaderTip(tip: tip) { library.dismissTip() }
        }
      }
      .padding(.horizontal, 12)
      // The rule runs on to the rail, in a shade just darker than the sky.
      Rectangle()
        .fill(theme.fill)
        .overlay(LuthorMark.edge)
        .frame(height: 3)
        .padding(.top, 6)
    }
    .padding(.top, 12)
    .background {
      // The sky of the logo, from the top edge of the window over to the right edge.
      ZStack {
        theme.fill
        LuthorMark.sky
      }
      .ignoresSafeArea(edges: .top)
    }
  }

  private var currentContextName: String {
    library.contexts.first { $0.id == library.currentContext }?.name ?? ""
  }

  /// The search box with the filter buttons, and the context switcher.
  private var topBar: some View {
    HStack(spacing: 12) {
      FilterBar(library: library, firstColumnWidth: firstColumnWidth)
      Spacer(minLength: 0)
      // In the window, not the toolbar: a toolbar that comes and goes with the project picked changes the
      // height of the title bar.
      if library.section == .projects, let projectID = shownProjectID {
        Button("Complete Project", systemImage: "checkmark.circle") { library.completeProject(projectID) }
          .help("Complete this project, its sub-projects and their open tasks")
      }
      ContextSwitcher(library: library)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
  }

  private var captureField: some View {
    TextField("New task in Inbox", text: $library.draft)
      .textFieldStyle(.plain)
      .font(.title3)
      .padding(12)
      .focused($captureFocused)
      .onSubmit { library.submit() }
      .onKeyPress(.downArrow) {
        library.moveSelection(by: 1)
        return .handled
      }
      .onKeyPress(.upArrow) {
        library.moveSelection(by: -1)
        return .handled
      }
  }

  private var isDelegating: Binding<Bool> {
    Binding(get: { library.delegatingTaskID != nil }, set: { if !$0 { library.delegatingTaskID = nil } })
  }

  private var shownProjectID: TaskID? {
    guard case .project(let projectID) = library.sidebarSelection else { return nil }
    return projectID
  }

  private var title: String {
    switch library.section {
    case .inbox: "Inbox"
    case .today: "Today"
    case .calendar: "Calendar"
    case .review: "Review"
    case .weeklyReview: "Reviews"
    case .projects: "Projects"
    case .priorities: "Prios"
    case .tags: "Tags"
    case .settings: "Settings"
    }
  }

  /// Reloads when another process or the sync service changes the log, polling slowly while the window is not
  /// the active one. A new watch starts with a reload, as changes made before it started were not seen; an
  /// unchanged log shows nothing new.
  private func watchLog(every interval: Duration) async {
    var monitor = configuration.makeChangeMonitor()
    await library.reloadInBackground()
    while !Task.isCancelled {
      try? await Task.sleep(for: interval)
      // Listing the folder can wait on the sync service, so the polling and the reading are off the main actor.
      let polled = await Task.detached { [monitor] () -> (FileChangeMonitor, Bool) in
        var polling = monitor
        let changed = polling.poll()
        return (polling, changed)
      }.value
      monitor = polled.0
      storage.refreshFolderStatus()
      if polled.1 {
        await library.reloadInBackground()
        storage.refreshCompaction()
      }
    }
  }
}

/// Shows which context the window is in; its menu switches to another context, creates one, renames this one or
/// deletes it, after asking.
/// It has no keyboard shortcuts, so it cannot be triggered by mistake.
private struct ContextSwitcher: View {
  private enum Naming {
    case new, rename
  }

  @Bindable var library: LibraryViewModel
  @State private var naming: Naming?
  @State private var name = ""
  @State private var confirmingDelete = false

  var body: some View {
    Menu {
      Picker("Context", selection: currentContext) {
        ForEach(library.contexts, id: \.id) { context in
          Text(context.name).tag(context.id)
        }
      }
      .pickerStyle(.inline)
      .labelsHidden()
      Divider()
      Button("New Context…") { start(.new, with: "") }
      Button("Rename Context…") { start(.rename, with: currentName) }
      Button("Edit Context…") { library.editContext(library.currentContext) }
      Divider()
      Button("Delete Context…", role: .destructive) { confirmingDelete = true }
        .disabled(library.contexts.count < 2)
    } label: {
      Label(currentName, systemImage: "square.stack")
        .font(Theme.section)
    }
    .menuStyle(.button)
    .buttonStyle(.borderless)
    .fixedSize()
    .alert(naming == .rename ? "Rename Context" : "New Context", isPresented: isNaming) {
      TextField("Name", text: $name)
      Button(naming == .rename ? "Rename" : "Create") { finish() }
      Button("Cancel", role: .cancel) {}
    }
    .confirmationDialog("Delete the context “\(currentName)”?", isPresented: $confirmingDelete) {
      Button("Delete Context", role: .destructive) { library.deleteContext(library.currentContext) }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("All its tasks, projects and tags are deleted too. This cannot be undone.")
    }
  }

  private var currentName: String {
    library.contexts.first { $0.id == library.currentContext }?.name ?? ""
  }

  private var currentContext: Binding<ContextID> {
    Binding(get: { library.currentContext }, set: { library.showContext($0) })
  }

  private var isNaming: Binding<Bool> {
    Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })
  }

  private func start(_ kind: Naming, with initialName: String) {
    name = initialName
    naming = kind
  }

  private func finish() {
    switch naming {
    case .new: library.createContext(named: name)
    case .rename: library.renameContext(library.currentContext, to: name)
    case nil: break
    }
  }
}
