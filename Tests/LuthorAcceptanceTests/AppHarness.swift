import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

/// The Mac app's window as it is after a launch on the log at `url`, on a day that is `today` (by default
/// a Monday).
@MainActor
func launchApp(
  on url: URL, context: ContextID = .default, today: CalendarDate = date("2026-10-19"),
  clock: (any WallClock)? = nil
) -> LibraryViewModel {
  launchApp(log: JSONLinesEventLog(fileURL: url), device: "mac", context: context, today: today, clock: clock)
}

/// The Mac app of the device `device`, working in the shared folder `folder`, as when the folder is synced
/// by Dropbox.
@MainActor
func launchApp(
  sharing folder: URL, as device: String, context: ContextID = .default, today: CalendarDate = date("2026-10-19"),
  segmentBytes: Int = DeviceFilesEventLog.defaultSegmentBytes
) -> LibraryViewModel {
  launchApp(
    log: DeviceFilesEventLog(directory: folder, deviceID: DeviceID(device), segmentBytes: segmentBytes),
    device: device, context: context, today: today)
}

/// The Mac app as it opens with `configuration`, the way `LuthorApp` builds it.
@MainActor
func launchApp(configuration: LuthorConfiguration, context: ContextID = .default) -> LibraryViewModel {
  launchApp(
    log: configuration.makeEventLog(), device: configuration.deviceID.rawValue, context: context,
    today: date("2026-10-19"))
}

@MainActor
func launchApp(
  log: any EventLog, device: String, context: ContextID = .default, today: CalendarDate = date("2026-10-19"),
  clock: (any WallClock)? = nil, snapshots: StateSnapshotFile? = nil
) -> LibraryViewModel {
  let library = LibraryViewModel(
    log: log,
    commands: Commands(deviceID: DeviceID(device), ids: UUIDGenerator(), clock: clock),
    context: context,
    today: { today },
    now: { 480 },
    snapshots: snapshots
  )
  library.reload()
  return library
}

extension LibraryViewModel {
  /// Types a title into the capture field of the list shown and presses Return.
  func capture(_ title: String) {
    draft = title
    submit()
  }

  /// Presses the plus button of the last column, typing a title and picking the kind of project: the column
  /// of the project shown, or the first column while none is.
  func createProject(_ title: String, kind: ProjectKind) throws -> TaskID {
    addProject(titled: title, kind: kind, under: shownProject?.id)
    return try #require(projects.first { $0.title == title }).id
  }

  /// Creates a context from the context switcher; the window switches to it.
  func createContext(_ name: String) throws -> ContextID {
    createContext(named: name)
    return try #require(contexts.first { $0.name == name }).id
  }

  func task(_ title: String) throws -> TaskID {
    try #require(tasks.first { $0.title == title }).id
  }
}
