import LuthorDomain
import LuthorViewModels
import SwiftUI

/// One task of the plan, of the candidates or of the leftovers, with the minutes it counts for and why it
/// sits there.
struct PlanRow: View {
  /// Where the task sits: in the plan of the day shown, among the candidates for it, or left over from an
  /// earlier day.
  enum Kind {
    case planned
    case candidate
    case leftOver
  }

  @Bindable var library: LibraryViewModel
  let entry: PlanEntry
  let kind: Kind
  @Environment(\.theme) private var theme
  /// Whether the pointer is over the row, and over its tick; on a task that could join the plan the row shows a
  /// chevron in place of the tick, to say a double click adds it, unless the pointer is on the tick itself.
  @State private var isHovering = false
  @State private var isOverTick = false

  private var offersPlan: Bool { kind != .planned }

  /// Whether the row is one of several tasks selected together, so the menu acts on all of them.
  private var selectedTogether: Bool {
    library.isBulkSelection && library.selectedIDs.contains(entry.task.id)
  }

  /// Whether the header of the candidates has the column on; it is the same list as far as the columns go.
  private func shows(_ column: ListColumn) -> Bool {
    library.isColumnShown(column, inList: LibraryViewModel.candidatesListID)
  }

  var body: some View {
    HStack(spacing: TaskColumns.spacing) {
      if shows(.status) {
        Button {
          library.complete(entry.task.id)
        } label: {
          Image(
            systemName: offersPlan && isHovering && !isOverTick
              ? "chevron.left" : library.mode(of: entry.task.id) == .multiple ? "square" : "circle")
        }
        .buttonStyle(.plain)
        .frame(width: TaskColumns.checkbox)
        .onHover { isOverTick = $0 }
        .help(
          offersPlan && isHovering && !isOverTick
            ? "Double-click to add to the plan"
            : library.mode(of: entry.task.id) == .multiple ? "Done this time" : "Complete")
      }
      if shows(.duration) {
        Text(entry.isUnestimated ? "~\(entry.minutes)m" : "\(entry.minutes)m")
          .font(.caption)
          .foregroundStyle(.secondary)
          .frame(width: TaskColumns.duration, alignment: .trailing)
          .help(entry.isUnestimated ? "Unestimated: counts at the default estimate" : "Estimate")
      }
      if shows(.priority) {
        // The clear colour keeps the cell's room when it is empty, as in the other lists.
        ZStack {
          Color.clear.frame(height: 1)
          if let priority = entry.task.priority {
            Image(systemName: priority.symbol)
              .foregroundStyle(.secondary)
              .help(priority.title)
          }
        }
        .frame(width: TaskColumns.priority)
      }
      if shows(.when) {
        ZStack(alignment: .leading) {
          Color.clear.frame(height: 1)
          if let day = library.listedDate(of: entry.task.id) {
            Text(day.isoString)
              .font(.caption)
              .foregroundStyle(theme.ink)
              .help(library.scheduledDate(of: entry.task.id) == nil ? "Due" : "Planned for")
          }
        }
        .frame(width: TaskColumns.date, alignment: .leading)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.task.title)
        // The columns show what the reason of a candidate or a leftover says; only the plan keeps it.
        if kind == .planned {
          Text(entry.reason)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, -5)
    .selectionBackground(library.selectedIDs.contains(entry.task.id))
    .draggable(entry.task.id.rawValue)
    .onHover { isHovering = $0 }
    .simultaneousGesture(
      TapGesture(count: 2).onEnded {
        if offersPlan && !isOverTick { library.addToPlan(entry.task.id) }
      }
    )
    .contextMenu {
      switch kind {
      case .planned:
        Button("Move Earlier") { library.moveInPlan(entry.task.id, by: -1) }
        Button("Move Later") { library.moveInPlan(entry.task.id, by: 1) }
        Button("Remove from Plan") { library.removeFromPlan(entry.task.id) }
      case .candidate:
        if selectedTogether {
          Button("Add \(library.selectedIDs.count) Tasks to Plan") { library.addSelectedToPlan() }
        } else {
          Button("Add to Plan") { library.addToPlan(entry.task.id) }
        }
      case .leftOver:
        if selectedTogether {
          Button("Plan \(library.selectedIDs.count) Tasks for This Day") { library.addSelectedToPlan() }
        } else {
          Button("Plan for This Day") { library.addToPlan(entry.task.id) }
        }
        Button("Back to the List") { library.removeFromPlan(entry.task.id) }
      }
      Divider()
      Button("Show in Projects") { library.showInProjects(entry.task.id) }
      DecisionMenuItems(library: library, taskID: entry.task.id)
    }
  }
}
