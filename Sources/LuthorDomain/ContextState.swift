/// What one context holds. Everything a list shows comes from here, so nothing of another context can reach it.
public struct ContextState: Equatable, Sendable {
  public let id: ContextID
  /// Every open task of the context, in the inbox or in a project, in capture order. Projects are not among them.
  public let openTasks: [TaskItem]
  /// Open projects of the context in creation order.
  public let projects: [Project]
  /// Completed and dropped tasks of the context, in the order they were.
  public let completedTasks: [Completed<TaskItem>]
  /// Completed and dropped projects of the context, in the order they were.
  public let completedProjects: [Completed<Project>]
  /// The open projects by ID, so walking a project tree looks each one up at once.
  private let projectsByID: [TaskID: Project]

  init(
    id: ContextID,
    openTasks: [TaskItem],
    projects: [Project],
    completedTasks: [Completed<TaskItem>] = [],
    completedProjects: [Completed<Project>] = []
  ) {
    self.id = id
    self.openTasks = openTasks
    self.projects = projects
    self.completedTasks = completedTasks
    self.completedProjects = completedProjects
    projectsByID = Dictionary(projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
  }

  /// Open tasks of the context filed in no project, clarified or not, in capture order: the inbox is where they live
  /// until they are filed.
  public var inbox: [TaskItem] {
    openTasks.filter { $0.parentID == nil }
  }

  /// Projects of the context that are nested in none, in creation order.
  public var topLevelProjects: [Project] {
    projects.filter { $0.parentID == nil }
  }

  /// The open tasks of the context with one of these priorities, the most urgent priority first and each in
  /// capture order. `nil` stands for no priority, listed last. An empty set lists nothing.
  public func tasks(prioritised priorities: Set<Priority?>) -> [TaskItem] {
    (Priority.allCases.map { Optional($0) } + [nil]).filter(priorities.contains).flatMap { priority in
      openTasks.filter { $0.priority == priority }
    }
  }

  /// The open sub-projects of a project, in the order they were added to it.
  public func subprojects(of projectID: TaskID) -> [Project] {
    guard let parent = project(projectID) else { return [] }
    return parent.children.compactMap { child in
      guard case .project(let id) = child else { return nil }
      return project(id)
    }
  }

  /// Every open task of a project, those of its sub-projects too, as one flat list: the project's own first,
  /// then each sub-project's in turn.
  public func allTasks(of projectID: TaskID) -> [TaskItem] {
    guard let project = project(projectID) else { return [] }
    return project.children.flatMap { child -> [TaskItem] in
      switch child {
      case .task(let task): [task]
      case .project(let id): allTasks(of: id)
      }
    }
  }

  /// The tasks of a project's subtree that the project hands out, as if it had no parent. Parallel: every
  /// child is active, a sub-project with its own next actions. Sequential: only the first child is. A project
  /// that was dropped is not listed, so it hands out none, nor do the sub-projects in it.
  public func nextActions(of projectID: TaskID) -> [TaskItem] {
    handedOut(by: projectID, keepingSomeday: false)
  }

  private func handedOut(by projectID: TaskID, keepingSomeday: Bool) -> [TaskItem] {
    guard let project = self.project(projectID) else { return [] }
    let active =
      switch project.kind {
      case .parallel: project.children
      case .sequential: Array(project.children.prefix(1))
      }
    return active.flatMap { child -> [TaskItem] in
      switch child {
      // A someday task is kept out of next actions until it is promoted to another priority.
      case .task(let task): task.priority == .someday && !keepingSomeday ? [] : [task]
      case .project(let id): handedOut(by: id, keepingSomeday: keepingSomeday)
      }
    }
  }

  /// The tasks of the context's projects that can be worked on now: every ancestor lets them be.
  public var nextActions: [TaskItem] {
    topLevelProjects.flatMap { nextActions(of: $0.id) }
  }

  /// The next actions as if no task were someday: what the projects hand out for a day to be planned from, where a
  /// someday task is offered last instead of being kept out.
  public var plannableTasks: [TaskItem] {
    topLevelProjects.flatMap { handedOut(by: $0.id, keepingSomeday: true) }
  }

  private func project(_ projectID: TaskID) -> Project? {
    projectsByID[projectID]
  }
}
