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
    notes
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

/// Settings → Calendar: how far ahead an import reaches, a button that imports a calendar file, as File →
/// Import Calendar… does, and the calendars subscribed to by their secret address, each with a Refresh button.
struct CalendarSettingsColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var session: CalendarImportSession?
  @State private var offered: RemovalOffer?
  @State private var refreshing: String?
  @State private var newName = ""
  @State private var newAddress = ""
  @State private var newContext: ContextID?

  /// The events an automatic refresh found a calendar no longer has, shown in the import sheet for the user to
  /// confirm their removal.
  private struct RemovalOffer: Identifiable {
    let sourceID: String
    let session: CalendarImportSession
    var id: String { sourceID }
  }

  var body: some View {
    Form {
      Section("Import") {
        Button("Import Calendar…") { session = LibraryFileImports.calendar(into: library) }
        Stepper(
          "Furthest calendar import: \(library.globalSettings.maxCalendarFutureMonths) months",
          value: maxFutureBinding, in: 1...Settings.maxCalendarFutureMonthsLimit)
      }
      Section("Subscribed calendars") {
        ForEach(library.calendarSources) { source in
          sourceRow(source)
        }
        Text("The address is a secret: it is kept in this Mac's Keychain, never in the log or in Dropbox.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Section("Add a calendar") {
        labeled("Name") {
          TextField("Name", text: $newName)
            .textFieldStyle(.roundedBorder)
        }
        labeled("Secret address (https://… or webcal://…)") {
          SecureField("Secret address", text: $newAddress)
            .textFieldStyle(.roundedBorder)
        }
        labeled("Context") {
          Picker("Context", selection: contextBinding) {
            ForEach(library.contexts, id: \.id) { context in Text(context.name).tag(context.id) }
          }
          .pickerStyle(.menu)
        }
        Button("Add Calendar", action: add)
          .disabled(newName.isEmpty || newAddress.isEmpty)
      }
    }
    .formStyle(.grouped)
    .frame(width: 360)
    .sheet(item: $session) { session in
      CalendarImportSheet(session: session) { self.session = nil }
    }
    .sheet(item: $offered) { offer in
      CalendarImportSheet(session: offer.session) {
        library.dismissCalendarRemovalOffer(of: offer.sourceID)
        offered = nil
      }
    }
  }

  /// A label on a line of its own, the field under it.
  private func labeled(_ title: String, @ViewBuilder field: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
      field().labelsHidden()
    }
  }

  private func sourceRow(_ source: CalendarSource) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        VStack(alignment: .leading) {
          Text(source.name)
          Text(library.contexts.first { $0.id == source.contextID }?.name ?? "Missing context")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button("Refresh") { refresh(source) }
          .disabled(refreshing != nil)
        Button(role: .destructive) {
          library.removeCalendarSource(source.id)
        } label: {
          Image(systemName: "minus.circle")
        }
        .buttonStyle(.borderless)
        .help("Remove this calendar and forget its address. The events it brought stay.")
        .accessibilityLabel("Remove \(source.name)")
      }
      HStack {
        Toggle("Refresh automatically", isOn: autoRefreshBinding(source))
        Spacer()
        Stepper(
          "\(source.refreshMinutes) min", value: minutesBinding(source),
          in: CalendarSource.minimumRefreshMinutes...CalendarSource.maximumRefreshMinutes, step: 5
        )
        .disabled(!source.autoRefresh)
        .help("Minutes between two automatic refreshes")
      }
      if let offer = library.calendarRemovalOffer(of: source.id) {
        HStack {
          Label(
            "\(offer.missingEvents.count) event(s) are no longer in this calendar", systemImage: "calendar.badge.minus"
          )
          .font(.callout)
          Spacer()
          Button("Review…") { offered = RemovalOffer(sourceID: source.id, session: offer) }
        }
      }
    }
  }

  private func autoRefreshBinding(_ source: CalendarSource) -> Binding<Bool> {
    Binding(
      get: { source.autoRefresh },
      set: { library.setCalendarAutoRefresh(source.id, enabled: $0, minutes: source.refreshMinutes) })
  }

  private func minutesBinding(_ source: CalendarSource) -> Binding<Int> {
    Binding(
      get: { source.refreshMinutes },
      set: { library.setCalendarAutoRefresh(source.id, enabled: source.autoRefresh, minutes: $0) })
  }

  private func refresh(_ source: CalendarSource) {
    refreshing = source.id
    Task {
      session = await library.refreshCalendarSource(source.id)
      refreshing = nil
    }
  }

  private func add() {
    if library.addCalendarSource(name: newName, address: newAddress, context: contextBinding.wrappedValue) {
      newName = ""
      newAddress = ""
    }
  }

  /// The context the new calendar feeds: the one picked, else the one shown.
  private var contextBinding: Binding<ContextID> {
    Binding(get: { newContext ?? library.currentContext }, set: { newContext = $0 })
  }

  private var maxFutureBinding: Binding<Int> {
    Binding(
      get: { library.globalSettings.maxCalendarFutureMonths },
      set: { library.changeGlobalMaxCalendarFutureMonths($0) })
  }
}
