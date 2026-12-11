import LuthorDomain
import LuthorViewModels
import SwiftUI

/// Column 0 of the projects while something is searched for or filtered: every task and project that matches, at
/// any depth, each with the projects it is filed in. Picking one opens its path in the columns to the right,
/// as the project columns would, with the filter still set.
struct FilterResultsColumn: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    let results = library.filterResults
    VStack(spacing: 0) {
      HStack {
        Text(results.count == 1 ? "1 result" : "\(results.count) results")
          .font(.callout)
          .foregroundStyle(.secondary)
        Spacer()
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      Divider()
      if results.isEmpty {
        Text("Nothing matches")
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        List(selection: picked) {
          ForEach(results, id: \.id) { item in
            ResultRow(item: item, location: library.location(of: item), isWaiting: library.isWaiting(item.id))
              .tag(item.id)
          }
        }
        .accentSelectionOnly()
      }
    }
    .resizableColumn(library, id: "results", usually: 300)
  }

  /// The task picked in the columns, else the project shown, so the row of what is open stands out.
  private var picked: Binding<TaskID?> {
    Binding(
      get: { library.selection ?? library.shownProject?.id },
      set: { if let id = $0 { library.showResult(id) } })
  }
}

/// One result: a task's circle or its project's symbol, the title, and where it is filed.
private struct ResultRow: View {
  let item: TaskItem
  let location: String?
  let isWaiting: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 6) {
        if isWaiting { WaitingMark() }
        Label(item.title, systemImage: item.kind?.symbol ?? "circle")
          .lineLimit(1)
      }
      if let location {
        Text(location)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .padding(.leading, 26)
      }
    }
    .padding(.vertical, 2)
  }
}
