import LuthorDomain

// Undo and redo of the commands run in this session. Each appends new events that put back what the command
// changed (or write it again); nothing written to the log is ever edited or removed.
extension LibraryViewModel {
  public var canUndo: Bool { !undoSteps.isEmpty }
  public var canRedo: Bool { !redoSteps.isEmpty }

  /// Takes back the last command run here that can be taken back. Does nothing when there is none.
  public func undo() {
    guard let step = undoSteps.last else { return }
    if let demoted = demotedProjectID(in: step), hasFiledItems(demoted) {
      // A project that tasks were added to stays a project; the step is spent.
      undoSteps.removeLast()
      return
    }
    let written = perform(recordsUndo: false) { (log) throws(CommandError) in
      commands.append(step.backward, log: log)
    }
    guard !written.isEmpty else { return }
    undoSteps.removeLast()
    if step.isRedoable { redoSteps.append(step) }
    if let demoted = demotedProjectID(in: step) {
      if newItem?.parentID == demoted { newItem = nil }
      // The task is picked where it was, as it was before Add Tasks opened it as a project.
      showInProjects(demoted)
    }
  }

  /// The item a step turns back into a task, if it does.
  private func demotedProjectID(in step: UndoStep) -> TaskID? {
    for case .taskKindChanged(let changed) in step.backward where changed.kind == nil {
      return changed.taskID
    }
    return nil
  }

  private func hasFiledItems(_ projectID: TaskID) -> Bool {
    state.context(currentContext).projects.first { $0.id == projectID }?.children.isEmpty == false
  }

  /// Does again the command last undone, unless a new command was run since. Does nothing when there is none.
  public func redo() {
    guard let step = redoSteps.last else { return }
    // A step that cannot be done again (a copy that was deleted cannot come back) is dropped, not half done.
    guard !step.forward.isEmpty else {
      redoSteps.removeLast()
      return
    }
    let written = perform(recordsUndo: false) { (log) throws(CommandError) in
      commands.append(step.forward, log: log)
    }
    guard !written.isEmpty else { return }
    redoSteps.removeLast()
    undoSteps.append(step)
  }

  /// Runs commands that are one thing to the user, such as a split, so that Undo takes them all back at once and
  /// Redo does them all again, unless they cannot be done again (`redoable` false: Redo then does nothing). A command
  /// that cannot be taken back is left out of the step.
  func groupingUndo(redoable: Bool = true, _ commands: () -> Void) {
    guard undoGroup == nil else { return commands() }
    undoGroup = []
    commands()
    let steps = undoGroup ?? []
    undoGroup = nil
    guard !steps.isEmpty else { return }
    undoSteps.append(
      UndoStep(forward: redoable ? steps.flatMap(\.forward) : [], backward: steps.reversed().flatMap(\.backward)))
    redoSteps = []
  }
}
