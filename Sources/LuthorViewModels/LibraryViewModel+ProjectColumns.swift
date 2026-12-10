import LuthorDomain

extension LibraryViewModel {
  /// The completed items listed beside the open ones; none while they are hidden.
  struct Completion {
    var tasks: [Completed<TaskItem>] = []
    var projects: [Completed<Project>] = []

    init() {}

    init(_ context: ContextState, window: CompletedWindow, today: CalendarDate) {
      tasks = context.completedTasks.filter { window.includes(completedOn: $0.completedOn, today: today) }
      projects = context.completedProjects.filter { window.includes(completedOn: $0.completedOn, today: today) }
    }

    /// The completed sub-projects of a project, or the completed top-level projects.
    func projectEntries(under parentID: TaskID?) -> [ColumnEntry] {
      projects.filter { $0.item.parentID == parentID }.map { ColumnEntry.project($0.item) }
    }

    /// The completed sub-projects, then the completed tasks, filed in a project.
    func entries(under parentID: TaskID?) -> [ColumnEntry] {
      let subprojects = projects.filter { $0.item.parentID == parentID }.map { ColumnEntry.project($0.item) }
      return subprojects + tasks.filter { $0.item.parentID == parentID }.map { .task($0.item) }
    }
  }

  /// The top-level projects (the tasks filed in no project are in the inbox), then one column for each project on the
  /// path.
  func projectColumns(of context: ContextState, completed: Completion) -> [ProjectColumn] {
    let day = clock()
    let done = Set(completed.tasks.map(\.item.id))
    func within(_ entry: ColumnEntry) -> Bool {
      switch entry {
      case .project(let project): return passesFilter(project.id)
      case .task(let task):
        return passesFilter(task.id) && (done.contains(task.id) || isWithinFuture(task.id, inList: "top", today: day))
      }
    }
    let top = (context.topLevelProjects.map { ColumnEntry.project($0) } + completed.projectEntries(under: nil))
      .filter(within)
    var columns = [ProjectColumn(parentID: nil, entries: sorted(top, inList: "top"))]
    for projectID in path {
      let open = projects.first { $0.id == projectID }?.children.compactMap { entry($0) } ?? []
      let listed = (open + completed.entries(under: projectID)).filter(within)
      columns.append(
        ProjectColumn(parentID: projectID, entries: sorted(listed, inList: "project-\(projectID.rawValue)")))
    }
    return columns
  }
}
