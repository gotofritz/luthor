import LuthorDomain
import LuthorViewModels
import SwiftUI

/// An imported calendar event on the day grid: a fixed commitment the tasks flow round. Tinted apart from the
/// accent (tasks) and from the dashed grey of untracked time, with a stripe down its edge; it cannot be dragged or
/// changed here, as its source owns it. One matched to a task names the task, and its menu changes the match.
struct DayEventView: View {
  let library: LibraryViewModel
  let event: DayEvent
  let hourHeight: CGFloat

  var body: some View {
    let height = blockHeight(minutes: event.end - event.start, hourHeight: hourHeight)
    let task = library.matchedTask(of: event.key)?.title
    Group {
      if height < 44 {
        Text("\(event.title)  \(clockText(event.start))" + (task.map { "  → \($0)" } ?? ""))
          .lineLimit(1)
          .truncationMode(.tail)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Text(event.title)
            .lineLimit(1)
          Text("\(clockText(event.start)) - \(clockText(event.end))")
            .font(.caption)
            .foregroundStyle(.secondary)
          if let task {
            Label(task, systemImage: "link")
              .font(.caption)
              .lineLimit(1)
          }
        }
      }
    }
    .padding(.horizontal, 8)
    .compactBlock(height)
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: height, alignment: .top)
    .background(Color.indigo.opacity(0.22), in: .rect(cornerRadius: 5))
    .overlay(alignment: .leading) {
      UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 5)
        .fill(Color.indigo.opacity(0.8))
        .frame(width: 4)
    }
    .contentShape(.rect)
    .help(
      "\(clockText(event.start)) - \(clockText(event.end))  \(event.title) (imported)"
        + (task.map { ", matched to \($0)" } ?? "")
    )
    .matchable(library: library, key: event.key, title: event.title)
  }
}

/// The events of whole days that cover the day shown, in a strip above the hour grid.
struct AllDayEventsStrip: View {
  let library: LibraryViewModel
  let events: [ImportedEvent]

  var body: some View {
    if !events.isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        ForEach(events, id: \.key) { event in
          let task = library.matchedTask(of: event.key)?.title
          Label(event.title + (task.map { "  → \($0)" } ?? ""), systemImage: task == nil ? "calendar" : "link")
            .lineLimit(1)
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.indigo.opacity(0.22), in: .rect(cornerRadius: 5))
            .help("\(event.title), all day (imported)" + (task.map { ", matched to \($0)" } ?? ""))
            .matchable(library: library, key: event.key, title: event.title)
        }
      }
      .padding(.horizontal, 12)
      .padding(.bottom, 8)
    }
  }
}

extension View {
  /// Gives an imported event a menu to match it to a task, change the match or take it off, and the sheet that picks
  /// the task.
  func matchable(library: LibraryViewModel, key: ImportedEventKey, title: String) -> some View {
    modifier(MatchableEvent(library: library, key: key, title: title))
  }
}

private struct MatchableEvent: ViewModifier {
  let library: LibraryViewModel
  let key: ImportedEventKey
  let title: String
  @State private var picking = false

  func body(content: Content) -> some View {
    let matched = library.matchedTask(of: key) != nil
    content
      .contextMenu {
        Button(matched ? "Change Matched Task…" : "Match to Task…") { picking = true }
        if matched {
          Button("Unmatch") { library.unmatchEvent(key) }
        }
      }
      .sheet(isPresented: $picking) {
        MatchTaskSheet(library: library, key: key, title: title) { picking = false }
      }
  }
}

/// Picks the task an imported event is for, from the open tasks of the context, narrowed by what is typed.
private struct MatchTaskSheet: View {
  let library: LibraryViewModel
  let key: ImportedEventKey
  let title: String
  let close: () -> Void
  @State private var search = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Match \"\(title)\" to a task")
        .font(.headline)
      TextField("Search tasks", text: $search)
        .textFieldStyle(.roundedBorder)
      List(library.matchCandidates(matching: search), id: \.id) { task in
        Button {
          library.matchEvent(key, to: task.id)
          close()
        } label: {
          Text(task.title)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel, action: close)
          .keyboardShortcut(.cancelAction)
      }
    }
    .padding()
    .frame(width: 360, height: 400)
  }
}
