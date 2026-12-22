import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The cells of a `TaskRow`, each of the width of its column in the header above.
extension TaskRow {
  var titleCells: some View {
    HStack(spacing: 8) {
      if library.isWaiting(task.id) { WaitingMark() }
      Text(task.title)
        .strikethrough(isCompleted)
        .foregroundStyle(titleStyle)
      if let tags = tagLine(of: library.tagItems(of: task.id)) {
        Text(tags)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer()
    }
  }

  var durationCell: some View {
    ZStack(alignment: .trailing) {
      Color.clear.frame(height: 1)
      if let estimate = task.estimate {
        Text("\(estimate)m")
          .font(.caption)
          .foregroundStyle(.secondary)
          .help("Estimate")
      }
    }
    .frame(width: TaskColumns.duration, alignment: .trailing)
  }

  var dateCell: some View {
    ZStack(alignment: .leading) {
      Color.clear.frame(height: 1)
      if let day = library.listedDate(of: task.id) {
        Text(day.isoString)
          .font(.caption)
          .foregroundStyle(theme.ink)
          .help(library.scheduledDate(of: task.id) == nil ? "Deadline" : "Planned for")
      }
    }
    .frame(width: TaskColumns.date, alignment: .leading)
  }

  var priorityCell: some View {
    ZStack {
      Color.clear.frame(height: 1)
      if let priority = task.priority {
        Image(systemName: priority.symbol)
          .foregroundStyle(.secondary)
          .help(priority.title)
      }
    }
    .frame(width: TaskColumns.priority)
  }
}

/// The hourglass in front of a task that is waiting for someone, in the purple of the follow-up marks.
struct WaitingMark: View {
  var body: some View {
    Image(systemName: "hourglass")
      .foregroundStyle(Color.purple)
      .help("Waiting for someone")
  }
}
