import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The tip of the day, in the header to the right of the place's title. A click hides it until tomorrow. It
/// takes at most two lines of a width that leaves the title its room, and the whole text is in its help.
struct HeaderTip: View {
  let tip: TipItem
  let dismiss: () -> Void

  var body: some View {
    Button(action: dismiss) {
      Text(tip.text)
        .font(.system(size: 12, weight: .medium))
        .italic()
        .multilineTextAlignment(.trailing)
        .lineLimit(2)
        .foregroundStyle(.white.opacity(0.85))
        .frame(maxWidth: 420, alignment: .trailing)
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

  var body: some View {
    Form {
      Section {
        Toggle("Show a tip in the header", isOn: enabledBinding)
      }
      Section("Tips") {
        ForEach(library.tips) { tip in
          TipRow(tip: tip, library: library)
        }
        HStack {
          TextField("New tip", text: $newTip, axis: .vertical)
            .onSubmit(add)
          Button("Add", systemImage: "plus.circle", action: add)
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .disabled(newTip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      .disabled(!library.tipsEnabled)
    }
    .formStyle(.grouped)
    .frame(minWidth: 380, maxWidth: 520)
  }

  private var enabledBinding: Binding<Bool> {
    Binding(get: { library.tipsEnabled }, set: { library.setTipsEnabled($0) })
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
        .focused($focused)
        .onSubmit(save)
        .onChange(of: focused) { if !focused { save() } }
        // The text changed on another Mac, while this field is not being edited.
        .onChange(of: tip.text) { if !focused { text = tip.text } }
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
