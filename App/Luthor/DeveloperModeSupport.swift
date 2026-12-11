import AppKit
import Foundation
import LuthorDomain
import LuthorStore
import LuthorViewModels
import SwiftUI

/// Where Developer mode is kept: this Mac's defaults, never the log. It is read from any thread, each time a debug
/// line could be written, and switches itself off 24 hours after it was turned on.
enum DeveloperModeStore {
  private static let key = "developerMode"

  nonisolated static func current() -> DeveloperMode {
    UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(DeveloperMode.self, from: $0) }
      ?? DeveloperMode()
  }

  nonisolated static func isOn(at now: Date = Date()) -> Bool { current().isOn(at: now) }

  nonisolated static func set(_ isOn: Bool, now: Date = Date()) {
    let mode = isOn ? current().turnedOn(at: now) : current().turnedOff()
    if let data = try? JSONEncoder().encode(mode) { UserDefaults.standard.set(data, forKey: key) }
  }

  /// The app's version and build, such as `2.0.0 (161)`, for the first line of a session in the diagnostics log.
  nonisolated static var versionText: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "unknown"
    let build = info?["CFBundleVersion"] as? String ?? "unknown"
    return "\(version) (\(build))"
  }
}

extension LuthorConfiguration {
  /// The diagnostics log, verbose while Developer mode is on.
  func makeAppDiagnosticsLog() -> DiagnosticsLog {
    makeDiagnosticsLog(verbose: { DeveloperModeStore.isOn() })
  }

  /// What the log says when a session starts or Developer mode is turned on: which build, which Mac, which log.
  var sessionLine: String {
    "Luthor \(DeveloperModeStore.versionText), device \(deviceID.rawValue), log \(location.path)"
  }
}

/// What the Developer menu shows: the Developer Mode switch (kept in `DeveloperModeStore`) and whether Find Task by ID…
/// is open.
struct DeveloperState: Equatable {
  var isOn = DeveloperModeStore.isOn()
  var findingByID = false
}

extension LibraryViewModel {
  /// Lets the window write debug lines while Developer mode is on, starting with the build, Mac and log.
  func connectDeveloperMode(diagnostics: DiagnosticsLog, configuration: LuthorConfiguration) {
    isDeveloperMode = { DeveloperModeStore.isOn() }
    diagnostics.debug { "started: \(configuration.sessionLine)" }
  }
}

/// What goes with the Developer menu in the window: the Find Task by ID sheet, the switch written to the defaults and
/// the diagnostics log when it is changed, and a look at the clock when the app is used again, since Developer mode
/// switches itself off after 24 hours.
struct DeveloperPresentation: ViewModifier {
  @Binding var state: DeveloperState
  let library: LibraryViewModel
  let configuration: LuthorConfiguration

  func body(content: Content) -> some View {
    content
      .sheet(isPresented: $state.findingByID) {
        FindTaskByIDSheet(library: library) { state.findingByID = false }
      }
      .onChange(of: state.isOn) { _, isOn in
        DeveloperModeStore.set(isOn)
        configuration.makeAppDiagnosticsLog().record(
          "Developer mode turned \(isOn ? "on" : "off"): \(configuration.sessionLine)")
      }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
        state.isOn = DeveloperModeStore.isOn()
      }
  }
}

/// The Developer menu's Find Task by ID… sheet: the ID the diagnostics log names, as written there or whole.
struct FindTaskByIDSheet: View {
  let library: LibraryViewModel
  let done: () -> Void
  @State private var text = ""
  @State private var message: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Find Task by ID")
        .font(.headline)
      Text("The first eight characters of an ID, as the diagnostics log writes it, or the whole ID.")
        .font(.caption)
      TextField("ID", text: $text)
        .onSubmit(find)
      if let message {
        Text(message)
          .font(.caption)
      }
      HStack {
        Spacer()
        Button("Cancel", action: done)
          .keyboardShortcut(.cancelAction)
        Button("Find", action: find)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 380)
  }

  private func find() {
    switch library.findItem(byID: text) {
    case .found: done()
    case .notFound: message = "No task or project has an ID that starts like that."
    case .several(let count): message = "\(count) items start like that. Type more of the ID."
    }
  }
}

/// The Developer menu: the switch, and what helps read the diagnostics log it makes verbose.
@MainActor
struct DeveloperCommands: SwiftUI.Commands {
  let library: LibraryViewModel
  let configuration: LuthorConfiguration
  @Binding var state: DeveloperState

  var body: some SwiftUI.Commands {
    CommandMenu("Developer") {
      Toggle("Developer Mode", isOn: $state.isOn)
      Divider()
      Button("Find Task by ID…") { state.findingByID = true }
        .disabled(!state.isOn)
      Button("Copy ID of Selected Item") { copySelectedID() }
        .disabled(!state.isOn || selectedID == nil)
      Button("Reveal Diagnostics Log") {
        NSWorkspace.shared.activateFileViewerSelecting([configuration.diagnosticsURL])
      }
    }
  }

  /// The task selected, else the project shown.
  private var selectedID: TaskID? { library.selection ?? library.shownProject?.id }

  private func copySelectedID() {
    guard let id = selectedID else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(id.rawValue, forType: .string)
  }
}
