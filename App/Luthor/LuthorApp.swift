import AppKit
import Foundation
import LuthorDomain
import LuthorStore
import LuthorViewModels
import SwiftUI

/// The log of a window that has not yet been told where the tasks live: the first-start modal covers it.
private struct NoEventLog: EventLog {
  func readAll() throws(EventLogError) -> [EventEnvelope] { [] }
  func append(_ events: [EventEnvelope]) throws(EventLogError) {
    throw .ioFailure("no place for the log has been chosen")
  }
}

@main
struct LuthorApp: App {
  /// The `UserDefaults` key of the context shown last; per device, so it stays out of the log.
  private static let lastContextKey = "lastViewID"
  /// The `UserDefaults` keys of the place chosen for the log, per device, so they stay out of the log too.
  private static let storageKindKey = "logStorageKind"
  private static let storageFolderKey = "logStorageDropboxFolder"
  /// The `UserDefaults` key of this Mac's own ID, made on first start; it names this Mac's file in the shared
  /// folder, since two Macs can have the same host name.
  private static let machineIDKey = "machineID"
  /// The `UserDefaults` key of the columns each list shows (JSON), per device like the place of the log.
  private static let listColumnsKey = "listColumns"
  private static let showDoneItemsKey = "showDoneItems"
  /// The key of the window on future tasks each view was left with (JSON).
  private static let futureWindowsKey = "futureWindows"
  /// The key of the window on completed tasks each view was left with (JSON).
  private static let completedWindowsKey = "completedWindows"
  private static let columnWidthsKey = "columnWidths"
  /// The key of whether Keep original duration was left ticked (JSON).
  private static let respectsEstimateKey = "respectsEstimate"
  /// The names and contexts of the subscribed calendars; their addresses are in the Keychain, not here.
  private static let calendarSourcesKey = "calendarSources"

  private let home = FileManager.default.homeDirectoryForCurrentUser
  private let environment: [String: String]
  @State private var storageController: StorageController
  @State private var configuration: LuthorConfiguration
  @State private var library: LibraryViewModel
  /// The ID of the request that disconnects this Mac, once the user has let it go ahead.
  @State private var dismissedNotice: String?
  /// The import of a calendar file being set up, shown in a sheet.
  @State private var calendarImport: CalendarImportSession?
  /// The Developer menu's switch and its Find Task by ID sheet.
  @State private var developer = DeveloperState()

  init() {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let environment = Self.environment()
    let saved = LogStorage(
      kindName: UserDefaults.standard.string(forKey: Self.storageKindKey),
      dropboxFolderPath: UserDefaults.standard.string(forKey: Self.storageFolderKey), home: home)
    // The device ID is the same wherever the log lives; Dropbox needs it to name this Mac's file.
    let deviceID = Self.keptDeviceID(
      Self.configuration(
        environment, home, LogStorage(kind: .dropbox, dropboxFolder: LogStorage.defaultDropboxFolder(home: home))
      ).deviceID, environment: environment)
    let controller = StorageController(
      saved: saved, home: home, deviceID: deviceID,
      lockedByEnvironment: LuthorConfiguration.environmentSetsLocation(environment)
    ) { choice in
      UserDefaults.standard.set(choice.kindName, forKey: Self.storageKindKey)
      UserDefaults.standard.set(choice.dropboxFolder.path, forKey: Self.storageFolderKey)
    }
    let configuration = Self.configuration(environment, home, saved)
    self.environment = environment
    _storageController = State(initialValue: controller)
    _configuration = State(initialValue: configuration)
    _library = State(
      initialValue: Self.makeLibrary(
        log: controller.needsSetup ? NoEventLog() : configuration.makeEventLog(), configuration: configuration,
        context: UserDefaults.standard.string(forKey: Self.lastContextKey).map(ContextID.init) ?? .default))
  }

  /// Gives the running app its icon explicitly. ⌘-Tab and the Dock show the icon of the running process, and
  /// Launch Services can keep serving the generic one it cached before the app had an icon.
  private static func setApplicationIcon() {
    if let icon = NSImage(named: "AppIcon") {
      NSApplication.shared.applicationIconImage = icon
    }
  }

  /// The process environment, with the device name a Mac app started from the Finder cannot get from a
  /// shell read from the app's defaults instead: `defaults write com.gotofritz.luthor LUTHOR_DEVICE_ID desk`.
  private static func environment() -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    if environment["LUTHOR_DEVICE_ID"] == nil {
      environment["LUTHOR_DEVICE_ID"] = UserDefaults.standard.string(forKey: "LUTHOR_DEVICE_ID")
    }
    return environment
  }

  /// The ID of this Mac, made on first start and kept in the app's defaults, which are not synced.
  private static func machineID() -> String {
    MachineID.current(
      saved: UserDefaults.standard.string(forKey: machineIDKey), make: { UUID().uuidString },
      save: { UserDefaults.standard.set($0, forKey: machineIDKey) })
  }

  /// What was kept under the key, if it can be read.
  private static func saved<Value: Decodable>(_ key: String) -> Value? {
    UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
  }

  /// Keeps the value under the key in the app's defaults, which are not synced.
  private static func keep(_ value: some Encodable, as key: String) {
    guard let data = try? JSONEncoder().encode(value) else { return }
    UserDefaults.standard.set(data, forKey: key)
  }

  /// Opens the log in the place now chosen, staying in the context shown.
  private func openChosenPlace() {
    let configuration = Self.configuration(environment, home, storageController.storage)
    self.configuration = configuration
    library = Self.makeLibrary(
      log: configuration.makeEventLog(), configuration: configuration, context: library.currentContext)
    wireCompaction()
    startBackups()
  }

  fileprivate static func backupStamp() -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyyMMdd-HHmmss"
    return formatter.string(from: Date())
  }

  /// Saves the contexts, tags, tasks and projects as a YAML file the user names.
  private func exportToText() {
    guard let text = library.exportText() else { return }
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "luthor.yml"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      try text.write(to: url, atomically: true, encoding: .utf8)
    } catch {
      NSAlert(error: error).runModal()
    }
  }

  var body: some Scene {
    Window("Luthor", id: "library") {
      LibraryView(library: library, configuration: configuration)
        .themed(library.contextSettings.themeAccent)
        .onAppear {
          Self.setApplicationIcon()
          wireCompaction()
          startBackups()
        }
        .environment(storageController)
        .sheet(item: $calendarImport) { session in
          CalendarImportSheet(session: session) { calendarImport = nil }
        }
        .modifier(DeveloperPresentation(state: $developer, library: library, configuration: configuration))
        .sheet(isPresented: .constant(storageController.needsSetup)) {
          StorageSetupSheet(controller: storageController)
        }
        .sheet(isPresented: .constant(storageController.thisDeviceRetirement != nil)) {
          DisconnectedMacSheet(controller: storageController)
        }
        .sheet(item: pendingDisconnectNotice) { notice in
          DisconnectNoticeSheet(controller: storageController, notice: notice) { dismissedNotice = notice.id }
        }
        .onChange(of: storageController.thisDeviceRetirement) { library.reload() }
        .onChange(of: storageController.storage) { openChosenPlace() }
        .onChange(of: library.currentContext, initial: true) { _, context in
          UserDefaults.standard.set(context.rawValue, forKey: Self.lastContextKey)
        }
    }
    .defaultSize(width: 760, height: 640)
    .commands {
      DeveloperCommands(library: library, configuration: configuration, state: $developer)
      CommandGroup(replacing: .importExport) {
        Button("Export to Text…") { exportToText() }
        Button("Import from Text…") { LibraryFileImports.text(into: library) }
        Button("Import Calendar…") { calendarImport = LibraryFileImports.calendar(into: library) }
      }
      // A text field being edited keeps its own undo; otherwise Undo and Redo take back and redo commands.
      CommandGroup(replacing: .undoRedo) {
        Button("Undo") {
          if let manager = Self.textUndoManager, manager.canUndo { manager.undo() } else { library.undo() }
        }
        .keyboardShortcut("z", modifiers: .command)
        Button("Redo") {
          if let manager = Self.textUndoManager, manager.canRedo { manager.redo() } else { library.redo() }
        }
        .keyboardShortcut("z", modifiers: [.command, .shift])
      }
      CommandGroup(replacing: .appSettings) {
        Button("Settings…") { library.show(.settings) }
          .keyboardShortcut(",", modifiers: .command)
      }
      CommandMenu("Task") {
        Button("Complete") { library.completeSelected() }
          .keyboardShortcut(.return, modifiers: .command)
          .disabled(library.selection == nil)
        Menu("Priority") {
          ForEach(Priority.allCases, id: \.self) { priority in
            Button(priority.title, systemImage: priority.symbol) { library.prioritizeSelected(as: priority) }
          }
          Divider()
          Button("None") { library.prioritizeSelected(as: nil) }
        }
        .disabled(library.selection == nil)
        Menu("Estimate") {
          ForEach([5, 15, 30, 60], id: \.self) { minutes in
            Button("\(minutes)m") { library.estimateSelected(as: minutes) }
          }
          Divider()
          Button("None") { library.estimateSelected(as: nil) }
        }
        .disabled(library.selection == nil)
        Button("Duplicate") { library.duplicateSelected() }
          .keyboardShortcut("d", modifiers: [.command, .shift])
          .disabled(library.selection == nil)
        Divider()
        // ⌥⌘1 to ⌥⌘9 file the selected task into the first nine projects.
        Menu("Move to Project") {
          ForEach(Array(library.projects.enumerated()), id: \.element.id) { position, project in
            Button(project.title) { library.fileSelected(into: project.id) }
              .keyboardShortcut(Self.shortcut(for: position, modifiers: [.command, .option]))
          }
        }
        .disabled(library.selection == nil || library.projects.isEmpty)
        Menu("Move to Context") {
          ForEach(library.contexts.filter { $0.id != library.currentContext }, id: \.id) { context in
            Button(context.name) { library.moveSelected(toContext: context.id) }
          }
        }
        .disabled(library.selection == nil || library.contexts.count < 2)
      }
      CommandMenu("Plan") {
        Button("Show Today") {
          library.show(.today)
          library.showToday()
        }
        .keyboardShortcut("t", modifiers: [.command, .shift])
        Button("Show Calendar") { library.show(.calendar) }
          .keyboardShortcut("c", modifiers: [.command, .shift])
        Button("Show Day Review") { library.show(.review) }
          .keyboardShortcut("n", modifiers: [.command, .shift])
        Button("Show Project Reviews") { library.show(.weeklyReview) }
        Button("Mark Project Reviewed") { library.markProjectReviewed() }
          .keyboardShortcut("r", modifiers: [.command, .shift])
          .disabled(library.section != .weeklyReview || library.reviewProjectID == nil)
        Button("Previous Day") { library.showPreviousDay() }
          .keyboardShortcut("[", modifiers: .command)
        Button("Next Day") { library.showNextDay() }
          .keyboardShortcut("]", modifiers: .command)
        Divider()
        Button("Add to Plan") { library.addSelectedToPlan() }
          .keyboardShortcut("t", modifiers: .command)
        Button("Remove from Plan") { library.removeSelectedFromPlan() }
          .keyboardShortcut("t", modifiers: [.command, .option])
        Button("Move Earlier") { library.moveSelectedInPlan(by: -1) }
          .keyboardShortcut(.upArrow, modifiers: [.command, .option])
        Button("Move Later") { library.moveSelectedInPlan(by: 1) }
          .keyboardShortcut(.downArrow, modifiers: [.command, .option])
        Divider()
        Button("Defer to Tomorrow") { library.deferSelected() }
          .keyboardShortcut("d", modifiers: .command)
        Button("Wait for…") { library.delegatingTaskID = library.selection }
          .keyboardShortcut("l", modifiers: .command)
        Button("Send to Someday") { library.sendSelectedToSomeday() }
          .keyboardShortcut("y", modifiers: .command)
        Button("Skip This One") { library.skipSelected() }
          .disabled(library.selection.flatMap { library.repeatRule(of: $0) } == nil)
        Button("Drop Task") { library.dropSelected() }
          .keyboardShortcut(.delete, modifiers: [.command, .shift])
      }
    }
  }

  /// The undo manager of the text being edited, if a text field has the focus.
  private static var textUndoManager: UndoManager? {
    (NSApp.keyWindow?.firstResponder as? NSText)?.undoManager
  }

  private static func shortcut(for position: Int, modifiers: EventModifiers) -> KeyboardShortcut? {
    guard position < 9, let digit = "123456789".dropFirst(position).first else { return nil }
    return KeyboardShortcut(KeyEquivalent(digit), modifiers: modifiers)
  }
}

/// The device name kept for a shared folder (split out of the struct for its body length).
extension LuthorApp {
  /// The `UserDefaults` key of the device name first made for a shared folder, kept so a changed host name
  /// does not start a second file for this Mac.
  fileprivate static let deviceNameKey = "deviceName"
  fileprivate static func configuration(_ environment: [String: String], _ home: URL, _ storage: LogStorage?)
    -> LuthorConfiguration
  {
    LuthorConfiguration(
      environment: environment, home: home, machineID: machineID(),
      savedDeviceName: UserDefaults.standard.string(forKey: deviceNameKey), storage: storage)
  }

  /// Keeps the device name made the first time, unless the environment names the device.
  fileprivate static func keptDeviceID(_ id: DeviceID, environment: [String: String]) -> DeviceID {
    if (environment["LUTHOR_DEVICE_ID"] ?? "").isEmpty, id.rawValue != "local",
      UserDefaults.standard.string(forKey: deviceNameKey) == nil
    {
      UserDefaults.standard.set(id.rawValue, forKey: deviceNameKey)
    }
    return id
  }
}

// Settings → This Mac's compaction and disconnecting, wired to the app (split out for type_body_length).
extension LuthorApp {
  /// Gives Settings → This Mac its Compact Log button: the handshake with the other Macs for the place now in
  /// use, and the rebuild itself, after which the log is read again.
  fileprivate func wireCompaction() {
    storageController.handshake = configuration.makeCompactionHandshake()
    storageController.sharedFolder = configuration.syncDirectory
    storageController.now = { ISO8601DateFormatter().string(from: Date()) }
    storageController.disconnection = { request in
      let result = try LogCompactor.compact(
        configuration: configuration, ids: UUIDGenerator(), clock: SystemWallClock(), stamp: Self.backupStamp(),
        retiring: request.retiring, at: request.requestedAt, compaction: request.id,
        diagnostics: configuration.makeAppDiagnosticsLog())
      library.reload()
      return result
    }
    // A Mac that starts fresh is a new device: its name and machine ID are made again at the next start.
    storageController.startedFresh = {
      UserDefaults.standard.removeObject(forKey: Self.deviceNameKey)
      UserDefaults.standard.set(UUID().uuidString, forKey: Self.machineIDKey)
      let alert = NSAlert()
      alert.messageText = "Luthor starts as a new device next time"
      alert.informativeText = "This Mac's old log files were set aside, not deleted. Luthor quits now; open it again."
      alert.runModal()
      NSApplication.shared.terminate(nil)
    }
    storageController.compaction = {
      let result = try LogCompactor.compact(
        configuration: configuration, ids: UUIDGenerator(), clock: SystemWallClock(), stamp: Self.backupStamp(),
        diagnostics: configuration.makeAppDiagnosticsLog())
      library.reload()
      return result
    }
    storageController.refreshRetirement()
    storageController.refreshCompaction()
  }

  /// The request that disconnects this Mac, until it is answered or the user lets it go ahead.
  fileprivate var pendingDisconnectNotice: Binding<CompactionRequest?> {
    Binding(
      get: { storageController.disconnectNotice.flatMap { $0.id == dismissedNotice ? nil : $0 } },
      set: { _ in })
  }
}

// Backups of the log, run when the app opens (split out for type_body_length).
extension LuthorApp {
  /// Backs up the log if the last backup of this Mac is a day old, prunes old backups and makes the files private,
  /// away from the main thread. A failure is already in the diagnostics log, so there is nothing more to do with it.
  private func startBackups() {
    guard !storageController.needsSetup else { return }
    let (configuration, now, stamp) = (configuration, Date(), Self.backupStamp())
    Task.detached(priority: .utility) {
      try? LogBackups.maintain(
        configuration: configuration, now: now, stamp: stamp, diagnostics: configuration.makeAppDiagnosticsLog())
    }
  }
}

/// Making the model: what each view was left with comes from the app's defaults (in an extension so that the struct's
/// body stays within SwiftLint's `type_body_length`).
extension LuthorApp {
  private static func makeLibrary(
    log: any EventLog, configuration: LuthorConfiguration, context: ContextID
  ) -> LibraryViewModel {
    let diagnostics = configuration.makeAppDiagnosticsLog()
    let library = LibraryViewModel(
      log: log, commands: .onThisMac(deviceID: configuration.deviceID), context: context,
      listColumns: saved(Self.listColumnsKey) ?? [:], columnWidths: saved(Self.columnWidthsKey) ?? [:],
      futureWindows: saved(Self.futureWindowsKey) ?? [:],
      completedWindows: saved(Self.completedWindowsKey) ?? [:],
      showDoneItems: saved(Self.showDoneItemsKey) ?? true,
      respectsEstimate: saved(Self.respectsEstimateKey) ?? true,
      calendarSources: saved(Self.calendarSourcesKey) ?? [], calendarURLs: KeychainCalendarURLVault(),
      calendarFetcher: URLSessionCalendarFetcher(),
      snapshots: log is NoEventLog ? nil : configuration.makeSnapshotFile())
    library.onCalendarSourcesChanged = { keep($0, as: calendarSourcesKey) }
    library.onListColumnsChanged = { keep($0, as: listColumnsKey) }
    library.onFutureWindowsChanged = { keep($0, as: futureWindowsKey) }
    library.onCompletedWindowsChanged = { keep($0, as: completedWindowsKey) }
    library.onShowDoneItemsChanged = { keep($0, as: showDoneItemsKey) }
    library.onColumnWidthsChanged = { keep($0, as: columnWidthsKey) }
    library.onRespectsEstimateChanged = { keep($0, as: respectsEstimateKey) }
    library.onDiagnostic = { diagnostics.record($0) }
    library.connectDeveloperMode(diagnostics: diagnostics, configuration: configuration)
    library.reload()
    return library
  }
}
