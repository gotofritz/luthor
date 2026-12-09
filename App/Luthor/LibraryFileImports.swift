import AppKit
import LuthorViewModels
import UniformTypeIdentifiers

/// The File menu's imports: each asks for a file, reads it and hands it to the library.
@MainActor
enum LibraryFileImports {
  /// Adds the events of a YAML export the user picks that the log does not have yet.
  static func text(into library: LibraryViewModel) {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      library.importText(try String(contentsOf: url, encoding: .utf8))
    } catch {
      NSAlert(error: error).runModal()
    }
  }

  /// Starts importing the `.ics` file the user picks: the days to import are chosen in a sheet. `nil` when no file
  /// was picked or it holds no event.
  static func calendar(into library: LibraryViewModel) -> CalendarImportSession? {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    panel.allowedContentTypes = [UTType(filenameExtension: "ics")].compactMap { $0 }
    guard panel.runModal() == .OK, let url = panel.url else { return nil }
    do {
      let text = try String(contentsOf: url, encoding: .utf8)
      return library.beginCalendarImport(text: text, name: url.deletingPathExtension().lastPathComponent)
    } catch {
      NSAlert(error: error).runModal()
      return nil
    }
  }
}
