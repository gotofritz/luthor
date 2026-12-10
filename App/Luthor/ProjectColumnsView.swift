import AppKit
import LuthorDomain
import LuthorViewModels
import SwiftUI

/// What a click in a column picks.
private enum ColumnSelection: Hashable {
  case project(TaskID)
  case task(TaskID)
}

/// One column: the top-level projects, or the children of a project, and a plus button at its end.
struct ColumnView: View {
  @Bindable var library: LibraryViewModel
  let column: ProjectColumn
  /// Where the column is among the columns; the first lists the top-level projects.
  let position: Int
  /// Scrolls the column to the left edge, as Finder does; called on every click in it.
  let reveal: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      ListSortHeader(library: library, listID: column.id)
      list
    }
    // The first column, of the top-level projects, is narrower than the ones that list a project.
    .resizableColumn(library, id: column.id, usually: position == 0 ? 192 : 440) { fittedWidth }
  }

  /// The width that shows the titles whole. A column with none yet, but a task being added to it (a task that
  /// Add Tasks has just made a project), keeps the width of the column before it while that is typed, and is
  /// fitted to its title once saved.
  private var fittedWidth: Double? {
    if let title = library.widestTitle(inColumn: column.id) {
      return library.fittedWidth(forTitleWidth: titleWidth(title), inList: column.id)
    }
    guard position > 0, position <= library.columns.count, library.newItem?.parentID == column.parentID else {
      return nil
    }
    let before = library.columns[position - 1]
    return library.columnWidth(
      of: before.id, usually: position == 1 ? 192 : 440,
      fitted: library.widestTitle(inColumn: before.id).map {
        library.fittedWidth(forTitleWidth: titleWidth($0), inList: before.id)
      })
  }

  private var list: some View {
    List(selection: selection) {
      ForEach(column.entries) { entry in
        switch entry {
        case .project(let project):
          ProjectRow(library: library, project: project)
            .tag(ColumnSelection.project(project.id))
            .contentShape(Rectangle())
            .onTapGesture { click(.project(project.id)) }
            .dropDestination(for: String.self) { payloads, _ in
              library.drop(payloads, on: project.id)
            }
        case .task(let task):
          TaskRow(library: library, task: task, listID: column.id)
            .tag(ColumnSelection.task(task.id))
        }
      }
      AddItemRow(library: library, parentID: column.parentID)
    }
    .accentSelectionOnly()
    .dropDestination(for: String.self) { payloads, _ in
      library.drop(payloads, on: column.parentID)
    }
  }

  private var currentSelection: Set<ColumnSelection> {
    if position < library.path.count { return [.project(library.path[position])] }
    return Set(library.selectedIDs.map(ColumnSelection.task))
  }

  /// The project of the path this column leads to, else the tasks picked. A shift-click or command-click picks
  /// several tasks of the column together.
  private var selection: Binding<Set<ColumnSelection>> {
    Binding(
      get: { currentSelection },
      set: { picked in
        let current = currentSelection
        // A list that reports the selection it already has (as a column does when it appears, after Show in
        // Projects) picks nothing; a click on what is picked is handled by `click`.
        guard picked != current else { return }
        let tasks = Set(
          picked.compactMap { (item) -> TaskID? in
            if case .task(let taskID) = item { return taskID }
            return nil
          })
        if !tasks.isEmpty {
          library.focus(columnOf: column.parentID)
          library.setSelection(tasks)
        } else if let chosen = picked.subtracting(current).first ?? picked.first {
          choose(chosen)
        } else if Self.isMouseClick(NSApp.currentEvent) {
          // Only a click on the empty part of the column deselects. A list that is rebuilt (after Show in
          // Projects, say) reports its selection emptied with no click behind it, which must not clear the pick.
          library.deselectColumn(of: column.parentID)
        }
      }
    )
  }

  private static func isMouseClick(_ event: NSEvent?) -> Bool {
    guard let type = event?.type else { return false }
    return type == .leftMouseDown || type == .leftMouseUp || type == .rightMouseDown
  }

  /// A click. The list reports a change of its selection only, so a click on what is picked already, as the
  /// project whose column is open to the right, would do nothing; this one still closes what is picked beyond it.
  private func click(_ picked: ColumnSelection) {
    // The list takes a shift-click or a command-click for itself, as it adds to what is picked.
    if NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) { choose(picked) }
    reveal()
  }

  private func choose(_ picked: ColumnSelection) {
    switch picked {
    case .project(let projectID):
      library.open(.project(projectID))
    case .task(let taskID):
      library.pickTask(taskID, inColumnOf: column.parentID)
    }
  }
}

/// The plus button at the end of a column. It starts a new item in the project the column lists, a task or
/// a project (the first column lists top-level projects and starts only those); the card in the next column
/// edits it, and the row above the button shows its title as it is typed.
private struct AddItemRow: View {
  let library: LibraryViewModel
  /// The project the column lists; `nil` for the first column.
  let parentID: TaskID?

  var body: some View {
    if let item = library.newItem, item.parentID == parentID {
      NewItemRow(item: item)
    }
    Button {
      library.beginNewItem(under: parentID, kind: parentID == nil ? .project(.parallel) : .task)
    } label: {
      Image(systemName: "plus")
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(.borderless)
    .help(parentID == nil ? "Add a project" : "Add a task or a project")
    .accessibilityLabel("Add")
    // A list takes a drop only on its rows, and a drop on a project row nests inside it; this row is where
    // a project dropped on the column lands, so the first column's makes it top-level.
    .dropDestination(for: String.self) { payloads, _ in
      library.drop(payloads, on: parentID)
    }
  }
}

/// The item being added, in the column it will land in: a box that shows the title as it is typed on the
/// card, and cannot be typed in.
struct NewItemRow: View {
  let item: NewItemDraft

  var body: some View {
    let title = item.card.title
    Label(title.isEmpty ? "New \(item.kind.name)" : title, systemImage: item.kind.symbol)
      .foregroundStyle(title.isEmpty ? .secondary : .primary)
      .padding(6)
      .frame(maxWidth: .infinity, alignment: .leading)
      .overlay(RoundedRectangle(cornerRadius: 6).stroke(.secondary.opacity(0.5)))
      .accessibilityLabel("New item: \(title)")
  }
}

extension NewItemKind {
  /// The SF Symbol of the kind: a task's circle, or its project's.
  var symbol: String {
    switch self {
    case .task: "circle"
    case .project(let kind): kind.symbol
    }
  }

  /// What the kind is called, in lower case.
  var name: String {
    switch self {
    case .task: "task"
    case .project(.parallel): "parallel project"
    case .project(.sequential): "sequential project"
    }
  }
}

extension ProjectKind {
  /// The SF Symbol a project of this kind shows.
  var symbol: String {
    switch self {
    case .parallel: "list.bullet"
    case .sequential: "list.number"
    }
  }
}
