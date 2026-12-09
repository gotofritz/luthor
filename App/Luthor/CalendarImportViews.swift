import LuthorDomain
import LuthorViewModels
import SwiftUI

/// File > Import Calendar…: the days of an `.ics` file to import, then what was written and the events the file no
/// longer has, each with a tick: ticked ones are removed by Remove, the others stay on their days.
struct CalendarImportSheet: View {
  @Bindable var session: CalendarImportSession
  let close: () -> Void
  /// The keys of the missing events the user has left ticked for removal.
  @State private var removing: Set<ImportedEventKey>?

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Import calendar “\(session.name)”")
        .font(.headline)
      switch session.result {
      case nil:
        choosing
      case .imported(let count, let missing):
        imported(count: count, missing: missing)
      }
    }
    .padding()
    .frame(width: 440)
  }

  private var choosing: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(
        "The file holds events from \(session.sourceRange.lowerBound.isoString) to "
          + "\(session.sourceRange.upperBound.isoString). Events later than \(session.latestDay.isoString) are not "
          + "imported (Settings → Calendar → Furthest calendar import)."
      )
      .font(.callout)
      .foregroundStyle(.secondary)
      Form {
        DatePicker("First day", selection: day(\.firstDay), displayedComponents: .date)
        DatePicker("Last day", selection: day(\.lastDay), displayedComponents: .date)
      }
      notes
      HStack {
        Spacer()
        Button("Cancel", role: .cancel, action: close)
        Button("Import") { session.importEvents() }
          .keyboardShortcut(.defaultAction)
      }
    }
  }

  /// What the file holds that could not be imported properly, so it is never a surprise.
  @ViewBuilder private var notes: some View {
    if session.guessedZones > 0 {
      note("\(session.guessedZones) event(s) name a time zone this Mac does not know; they are read in your own.")
    }
    if session.notExpanded > 0 {
      note(
        "\(session.notExpanded) event(s) repeat in a way Luthor does not read; they are imported once, on their first day."
      )
    }
    if session.skipped > 0 {
      note("\(session.skipped) event(s) have no end or length and are left out.")
    }
  }

  private func note(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle")
      .font(.callout)
      .foregroundStyle(.secondary)
  }

  @ViewBuilder
  private func imported(count: Int, missing: [ImportedEvent]) -> some View {
    Text(count == 0 ? "Nothing changed: the days are up to date." : "\(count) event(s) added or updated.")
    if !missing.isEmpty {
      let ticked = removing ?? Set(missing.map(\.key))
      Text("The file no longer has these events. Tick the ones to remove from your days.")
        .font(.callout)
        .foregroundStyle(.secondary)
      List(missing, id: \.key) { event in
        Toggle(isOn: tick(event.key, ticked: ticked)) {
          VStack(alignment: .leading) {
            Text(event.title)
            Text(when(event)).font(.caption).foregroundStyle(.secondary)
          }
        }
      }
      .frame(height: min(CGFloat(missing.count) * 40 + 8, 220))
      HStack {
        Spacer()
        Button("Keep All", action: close)
        Button("Remove \(ticked.count)") {
          session.removeMissing(missing.map(\.key).filter(ticked.contains))
          close()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(ticked.isEmpty)
      }
    } else {
      HStack {
        Spacer()
        Button("Done", action: close)
          .keyboardShortcut(.defaultAction)
      }
    }
  }

  private func when(_ event: ImportedEvent) -> String {
    let day = event.start == event.end ? event.start.isoString : "\(event.start.isoString) – \(event.end.isoString)"
    guard let start = event.startMinute, let end = event.endMinute else { return day }
    return "\(day), \(clockText(start)) – \(clockText(end))"
  }

  private func tick(_ key: ImportedEventKey, ticked: Set<ImportedEventKey>) -> Binding<Bool> {
    Binding(
      get: { ticked.contains(key) },
      set: { isOn in
        var next = ticked
        if isOn { next.insert(key) } else { next.remove(key) }
        removing = next
      })
  }

  private func day(_ path: ReferenceWritableKeyPath<CalendarImportSession, CalendarDate>) -> Binding<Date> {
    Binding(
      get: { session[keyPath: path].startOfDay ?? Date() },
      set: { picked in
        guard let day = CalendarDate(dayOf: picked) else { return }
        session[keyPath: path] = day
      })
  }
}

/// Settings → Calendar: how far ahead an import reaches, and a button that imports a calendar file, as File →
/// Import Calendar… does.
struct CalendarSettingsColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var session: CalendarImportSession?

  var body: some View {
    Form {
      Section("Import") {
        Button("Import Calendar…") { session = LibraryFileImports.calendar(into: library) }
        Stepper(
          "Furthest calendar import: \(library.globalSettings.maxCalendarFutureMonths) months",
          value: maxFutureBinding, in: 1...Settings.maxCalendarFutureMonthsLimit)
      }
    }
    .formStyle(.grouped)
    .frame(width: 360)
    .sheet(item: $session) { session in
      CalendarImportSheet(session: session) { self.session = nil }
    }
  }

  private var maxFutureBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.maxCalendarFutureMonths },
      set: { library.changeGlobalMaxCalendarFutureMonths($0) })
  }
}
