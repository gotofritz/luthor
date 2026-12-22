import Foundation
import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The Today view: the day shown as a calendar, beside the candidates to
/// pull in and what is waited for. The calendar and the candidates share the list selection, so the arrow
/// keys walk through both and the Plan menu acts on the task selected.
struct TodayColumnsView: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    HStack(spacing: 0) {
      DayCalendarColumn(library: library)
      Divider()
      CandidatesColumn(library: library)
    }
  }
}

struct DayHeader: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    HStack {
      Button {
        library.showPreviousDay()
      } label: {
        Image(systemName: "chevron.left")
      }
      .help("Previous day")
      DayTitle(day: library.planDate)
      Button {
        library.showNextDay()
      } label: {
        Image(systemName: "chevron.right")
      }
      .help("Next day")
      Spacer()
      Button("Today") { library.showToday() }
        .disabled(library.planDate == library.today)
        .help("Go back to today")
    }
    .buttonStyle(.borderless)
    .padding(12)
  }
}

/// The weekday and date of the day shown, in an area as wide as the longest of them, so the buttons beside it do
/// not move from one day to the next.
struct DayTitle: View {
  let day: CalendarDate

  var body: some View {
    ZStack {
      Text("Wednesday 0000-00-00").hidden()
      Text("\(day.weekday.title) \(day.isoString)")
    }
    .font(Theme.section)
    .monospacedDigit()
    .lineLimit(1)
  }
}

/// What the column beside the day shows: the tasks that could be pulled in, or the delegated ones.
private enum CandidatesMode: String, CaseIterable {
  case candidates = "Candidates"
  case waiting = "Waiting for"
}

/// The tasks that could be pulled into the plan of the day, in the suggested order, or, switched over, the
/// delegated tasks of the context, who has them and since when. Tasks left over from earlier days wait at the
/// top of the candidates for a decision.
private struct CandidatesColumn: View {
  @Bindable var library: LibraryViewModel
  @State private var mode = CandidatesMode.candidates

  var body: some View {
    VStack(spacing: 0) {
      Picker("Show", selection: $mode) {
        ForEach(CandidatesMode.allCases, id: \.self) { mode in
          Text(mode.rawValue).tag(mode)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .overlay(alignment: .topTrailing) { waitingBadge }
      .padding(12)
      Divider()
      switch mode {
      case .candidates: candidates
      case .waiting: waiting
      }
    }
    .frame(width: 440)
    // The task picked in one list is not in the next, so its card goes when the list changes.
    .onChange(of: mode) { library.setSelection([]) }
  }

  /// How many tasks are waiting for someone, on the corner of the Waiting for tab like an app icon's badge; nothing when none.
  @ViewBuilder private var waitingBadge: some View {
    if !library.waiting.isEmpty {
      Text("\(library.waiting.count)")
        .font(.caption2.bold())
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .frame(minWidth: 16, minHeight: 16)
        .background(Color.red, in: Capsule())
        .offset(x: 6, y: -8)
        .accessibilityLabel("\(library.waiting.count) waiting")
        .allowsHitTesting(false)
    }
  }

  private var candidates: some View {
    VStack(spacing: 0) {
      ListSortHeader(library: library, listID: LibraryViewModel.candidatesListID)
      candidateList
    }
  }

  private var candidateList: some View {
    ScrollViewReader { scroller in
      candidateRows
        // A task picked on the hour grid has its row, in any section, brought into view.
        .onChange(of: library.listScroll) { _, request in
          if let request { withAnimation { scroller.scrollTo(request.taskID) } }
        }
    }
  }

  private var candidateRows: some View {
    List(selection: multiSelection) {
      if !library.carryOver.isEmpty {
        Section("Left over from earlier days") {
          ForEach(library.sortedCarryOver, id: \.entry.task.id) { leftOver in
            PlanRow(library: library, entry: leftOver.entry, kind: .leftOver)
              .tag(leftOver.entry.task.id)
              .id(leftOver.entry.task.id)
          }
        }
      }
      ForEach(library.sortedCandidates, id: \.task.id) { entry in
        PlanRow(library: library, entry: entry, kind: .candidate)
          .tag(entry.task.id)
          .id(entry.task.id)
      }
      if !library.doneItems.isEmpty {
        Section("Done") {
          ForEach(library.doneItems, id: \.task.id) { entry in
            PlanRow(library: library, entry: entry, kind: .done)
              .tag(entry.task.id)
              .id(entry.task.id)
          }
        }
      }
    }
    .accentSelectionOnly()
    // A task dropped here, from the calendar, goes back to the candidates.
    .dropDestination(for: String.self) { items, _ in
      guard let dropped = items.first else { return false }
      library.removeFromPlan(TaskID(dropped))
      return true
    }
  }

  /// A click picks one task, a shift-click a range and a command-click adds one; several can be added to the plan
  /// together.
  private var multiSelection: Binding<Set<TaskID>> {
    Binding(
      get: { library.selectedIDs },
      // A list on its way out, after Show in Projects, reports its selection emptied: not a pick.
      set: { if library.section == .today { library.setSelection($0) } })
  }

  private var waiting: some View {
    List(selection: multiSelection) {
      ForEach(library.waiting, id: \.task.id) { item in
        VStack(alignment: .leading, spacing: 2) {
          Text(item.task.title)
          Text(detail(of: item))
            .font(.caption)
            .foregroundStyle(item.isFollowUpDue ? Color.orange : Color.secondary)
        }
        .tag(item.task.id)
        .contextMenu {
          Button("Stop Waiting") { library.reclaim(item.task.id) }
          Button("Done") { library.complete(item.task.id) }
          Button("Continue Now") { library.schedule(item.task.id, on: library.today) }
        }
      }
    }
    .accentSelectionOnly()
  }

  private func detail(of item: WaitingItem) -> String {
    var text = "\(item.delegation.person) since \(item.delegation.since.isoString)"
    if let followUp = item.delegation.followUpDate {
      text += item.isFollowUpDue ? ", follow up now" : ", follow up \(followUp.isoString)"
    }
    return text
  }
}

/// What can be decided about a task that is planned, left over or not done: tomorrow, another day, delegate,
/// someday or drop. Tomorrow and the other days count from the day shown.
struct DecisionMenuItems: View {
  @Bindable var library: LibraryViewModel
  let taskID: TaskID

  /// How many days after the day shown "Another Day" offers, beyond tomorrow.
  private static let laterDays = 2...8

  var body: some View {
    if library.canLogDone(taskID) {
      Button("Log Done") { library.logDone(taskID) }
    }
    if library.isRepeating(taskID) {
      Button("Task Finished") { library.finishTask(taskID) }
    }
    Button("Defer to Tomorrow") { library.deferToTomorrow(taskID) }
    Menu("Another Day") {
      ForEach(Self.laterDays, id: \.self) { offset in
        let day = library.planDate.adding(days: offset)
        Button("\(day.weekday.title) \(day.isoString)") { library.schedule(taskID, on: day) }
      }
    }
    WaitMenuItems(library: library, taskID: taskID)
    Button("Send to Someday") { library.sendToSomeday(taskID) }
    if library.repeatRule(of: taskID) != nil {
      Button("Skip This One") { library.skip(taskID) }
    }
    Button("Drop Task") { library.dropTask(taskID) }
  }
}

/// Wait for…, which asks whom a task waits for, or, for a task that is waiting, Stop Waiting: one of the two, never
/// both. Every menu of a task offers it, so the task can be handed over from any view.
struct WaitMenuItems: View {
  let library: LibraryViewModel
  let taskID: TaskID

  var body: some View {
    switch library.waitMenuChoice(of: taskID) {
    case .waitFor: Button("Wait for…") { library.delegatingTaskID = taskID }
    case .stopWaiting: Button("Stop Waiting") { library.reclaim(taskID) }
    }
  }
}

/// Asks whom a task is handed to, and optionally the day to follow up.
struct DelegateSheet: View {
  @Bindable var library: LibraryViewModel
  @State private var name = ""
  @State private var followsUp = false
  @State private var followUpDay = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()

  var body: some View {
    Form {
      TextField("Waiting for", text: $name)
        .onSubmit(delegate)
      Toggle("Follow up on a day", isOn: $followsUp)
      if followsUp {
        DatePicker("Follow-up day", selection: $followUpDay, displayedComponents: .date)
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { library.delegatingTaskID = nil }
        Button("Wait", action: delegate)
          .keyboardShortcut(.defaultAction)
          .disabled(name.allSatisfy(\.isWhitespace))
      }
    }
    .padding()
    .frame(width: 360)
  }

  private func delegate() {
    guard let taskID = library.delegatingTaskID else { return }
    library.delegate(taskID, to: name, followUp: followsUp ? calendarDate(of: followUpDay) : nil)
    library.delegatingTaskID = nil
  }

  private func calendarDate(of date: Date) -> CalendarDate? {
    let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
    guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
    return CalendarDate(year: year, month: month, day: day)
  }
}

/// The toggle between the plan of the day and its review, which are two faces of the same day. It sits in the
/// header of both, and the day shown stays when it is flipped.
struct PlanReviewToggle: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    Picker("Show", selection: Binding(get: { shown }, set: { library.show($0) })) {
      Text("Plan").tag(NavigationSection.today)
      Text("Review").tag(NavigationSection.review)
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    .fixedSize()
    .help("Plan the day, or look back on it")
  }

  private var shown: NavigationSection {
    library.section == .review ? .review : .today
  }
}
