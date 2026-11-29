import LuthorDomain
import LuthorViewModels
import SwiftUI
import UniformTypeIdentifiers

/// The tip of the day, in the header to the right of the place's title. A click hides it until tomorrow. It
/// takes at most four lines of a width that leaves the title its room (longer text is cut, and the whole of it is
/// in its help).
struct HeaderTip: View {
  let tip: TipItem
  let dismiss: () -> Void

  var body: some View {
    Button(action: dismiss) {
      Text(tip.text)
        .font(.system(size: 12, weight: .medium))
        .italic()
        .multilineTextAlignment(.trailing)
        .lineLimit(4)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.white.opacity(0.85))
        .frame(maxWidth: 560, alignment: .trailing)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .frame(maxWidth: .infinity, alignment: .trailing)
    .padding(.bottom, 4)
    .help("\(tip.text)\n\nClick to hide it until tomorrow")
  }
}

/// The Tips family of the settings: a switch at the top, then the list of tips, each a field that changes
/// its text, and a field that adds one. One tip shows a day, the one shown longest ago first.
struct TipsSettingsColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var newTip = ""
  @State private var replacing = false
  @State private var picking = false
  @State private var importError: String?

  var body: some View {
    Form {
      Section {
        Toggle("Show a tip in the header", isOn: enabledBinding)
      }
      Section("Import") {
        Toggle("Replace the tips there (off: add to them)", isOn: $replacing)
        Button("Import Tips…") { picking = true }
        if let importError {
          Text(importError).foregroundStyle(.red)
        }
      }
      Section("Tips") {
        HStack {
          TextField("New tip", text: $newTip, prompt: Text("New tip"), axis: .vertical)
            .labelsHidden()
            .lineLimit(1...8)
            .onSubmit(add)
          Button("Add", systemImage: "plus.circle", action: add)
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .disabled(newTip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        ForEach(library.tips) { tip in
          TipRow(tip: tip, library: library)
        }
      }
      .disabled(!library.tipsEnabled)
    }
    .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText]) { result in
      importFile(result)
    }
    .formStyle(.grouped)
    .frame(minWidth: 380, maxWidth: 520)
  }

  private var enabledBinding: Binding<Bool> {
    Binding(get: { library.tipsEnabled }, set: { library.setTipsEnabled($0) })
  }

  /// Reads the text file picked, one tip a line, and imports it as the switch says.
  private func importFile(_ result: Result<URL, any Error>) {
    importError = nil
    do {
      let url = try result.get()
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      library.importTips(try String(contentsOf: url, encoding: .utf8), replacing: replacing)
    } catch {
      importError = "Could not read the file: \(error.localizedDescription)"
    }
  }

  private func add() {
    library.addTip(newTip)
    newTip = ""
  }
}

/// One tip: its text is changed in place and kept when Return is pressed or the field loses the focus.
private struct TipRow: View {
  let tip: TipItem
  let library: LibraryViewModel
  @State private var text: String
  @FocusState private var focused: Bool

  init(tip: TipItem, library: LibraryViewModel) {
    self.tip = tip
    self.library = library
    _text = State(initialValue: tip.text)
  }

  var body: some View {
    HStack {
      TextField("Tip", text: $text, axis: .vertical)
        .labelsHidden()
        // The whole text shows, wrapped; only a very long one scrolls.
        .lineLimit(1...8)
        .focused($focused)
        .onSubmit(save)
        .onChange(of: focused) { if !focused { save() } }
        // The text changed on another Mac, while this field is not being edited.
        .onChange(of: tip.text) { if !focused { text = tip.text } }
      Button("Show in Header", systemImage: "eye") { library.previewTip(tip.id) }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .help("Show this tip in the header, for a look. Nothing is recorded and the schedule is not changed")
      Button("Remove Tip", systemImage: "trash") { library.removeTip(tip.id) }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
  }

  private func save() {
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      text = tip.text
    } else if text != tip.text {
      library.editTip(tip.id, text: text)
    }
  }
}
