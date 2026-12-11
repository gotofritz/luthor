import LuthorStore
import LuthorViewModels
import SwiftUI

/// Settings → This Mac → Connected Devices: the Macs that have a log file in the shared folder, with a button to
/// disconnect one that is no longer used, and the ones disconnected before, which can be forgotten.
struct ConnectedDevicesSection: View {
  let controller: StorageController
  @State private var disconnecting: ConnectedDevice?
  @State private var typedName = ""

  private static let note = """
    Disconnecting a Mac rebuilds the log without waiting for it (see Compact Log): its tasks stay, its log file is \
    set aside as .compacted, and the Mac stops writing until it rejoins. The backup in backups/compact-… keeps \
    everything.
    """

  var body: some View {
    Section("Connected devices") {
      if controller.devices.isEmpty {
        Text("No other Mac has a log file in this folder.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      ForEach(controller.devices, id: \.token) { device in
        DeviceRow(device: device) {
          typedName = ""
          disconnecting = device
        }
      }
      if let declined = controller.declinedDisconnect {
        Text("\(declined) chose to stay connected.")
          .font(.caption)
        Button("Disconnect \(declined) Anyway…") { controller.forceDisconnect(declined) }
      }
      ForEach(controller.retiredDevices, id: \.device) { record in
        HStack {
          VStack(alignment: .leading) {
            Text(record.device)
            Text("Disconnected by \(record.retiredBy) on \(record.retiredAt)")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          Spacer()
          Button("Forget") { controller.forget(record.device) }
        }
      }
      if let message = controller.devicesMessage {
        Text(message)
          .font(.caption)
      }
      Text(Self.note)
        .font(.caption)
        .foregroundStyle(.secondary)
      Button("Refresh Devices") { controller.refreshDevices() }
    }
    .onAppear { controller.refreshDevices() }
    .sheet(item: $disconnecting) { device in
      DisconnectSheet(controller: controller, device: device, typedName: $typedName) { disconnecting = nil }
    }
  }
}

private struct DeviceRow: View {
  let device: ConnectedDevice
  let disconnect: () -> Void

  private var detail: String {
    var parts = ["\(device.events) events", "\(device.files) \(device.files == 1 ? "file" : "files")"]
    if let last = device.lastActivity {
      parts.append("last active \(last.formatted(.relative(presentation: .named)))")
    }
    return parts.joined(separator: " · ")
  }

  var body: some View {
    HStack {
      VStack(alignment: .leading) {
        Text(device.isThisDevice ? "\(device.token) (this Mac)" : device.token)
        Text(detail)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      if !device.isThisDevice {
        Button("Disconnect…", action: disconnect)
      }
    }
  }
}

/// Asks to disconnect a device; a device that wrote recently must be named in full.
private struct DisconnectSheet: View {
  let controller: StorageController
  let device: ConnectedDevice
  @Binding var typedName: String
  let done: () -> Void

  private var needsName: Bool { controller.requiresConfirmation(toDisconnect: device.token) }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Disconnect \(device.token)?")
        .font(.headline)
      Text(
        """
        The other Macs are asked to stop writing, then the log is rebuilt without waiting for \(device.token). \
        Its tasks stay. If it is still in use, it asks to stay connected and nothing changes until you decide.
        """
      )
      .font(.caption)
      if needsName {
        Text("\(device.token) wrote recently. Type its name to confirm.")
          .font(.caption)
        TextField("Name", text: $typedName)
      }
      HStack {
        Spacer()
        Button("Cancel", action: done)
          .keyboardShortcut(.cancelAction)
        Button("Disconnect") {
          controller.disconnect(device.token, typedName: typedName)
          done()
        }
        .disabled(needsName && typedName != device.token)
        .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 380)
  }
}

/// Shown on a Mac that another Mac disconnected: it writes nothing until it chooses.
struct DisconnectedMacSheet: View {
  let controller: StorageController

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("This Mac was disconnected")
        .font(.headline)
      if let record = controller.thisDeviceRetirement {
        Text("\(record.retiredBy) disconnected this Mac from the shared log on \(record.retiredAt).")
      }
      Text(
        """
        Nothing was deleted. Rejoin to take part again: what this Mac wrote meanwhile is merged back in. \
        Start Fresh sets this Mac's log files aside and starts as a new device. Or keep the log on this Mac only.
        """
      )
      .font(.caption)
      if let message = controller.devicesMessage {
        Text(message)
          .font(.caption)
      }
      HStack {
        Button("Use Home Folder") {
          controller.kind = .homeFolder
          controller.confirm()
        }
        Spacer()
        Button("Start Fresh") { controller.startFresh() }
        Button("Rejoin") { controller.rejoin() }
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 420)
    .interactiveDismissDisabled()
  }
}

/// Shown on a Mac while another asks to disconnect it: this Mac has stopped writing and can say no.
struct DisconnectNoticeSheet: View {
  let controller: StorageController
  let notice: CompactionRequest
  let dismiss: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("\(notice.device) is disconnecting this Mac")
        .font(.headline)
      Text(
        """
        This Mac has stopped writing while it waits. If this Mac is still in use, stay connected: the request ends \
        and nothing changes. Otherwise it is disconnected, and can rejoin later.
        """
      )
      .font(.caption)
      HStack {
        Spacer()
        Button("Let It Go Ahead", action: dismiss)
        Button("Stay Connected") { controller.stayConnected() }
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 420)
    .interactiveDismissDisabled()
  }
}
