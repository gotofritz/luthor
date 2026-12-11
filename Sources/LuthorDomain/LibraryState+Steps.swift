// The steps of a split task: tasks that share only the link to the task they were split off from. In their own
// file (SwiftLint file_length) rather than suppressed.
extension LibraryState {
  /// The task `taskID` was split off from, if it is a step and that task still exists.
  public func splitOrigin(of taskID: TaskID) -> TaskID? {
    splitOrigins[taskID].flatMap { hasTask($0) ? $0 : nil }
  }

  /// The task and each one it was split off from in turn, as far as the links go.
  func splitChain(from taskID: TaskID) -> [TaskID] {
    var chain = [taskID]
    while let origin = splitOrigin(of: chain[chain.count - 1]), !chain.contains(origin) {
      chain.append(origin)
    }
    return chain
  }

  /// The first task of the steps `taskID` belongs to: following the links back as far as they go. A task that
  /// is no step is its own first.
  public func splitRoot(of taskID: TaskID) -> TaskID {
    var current = taskID
    var seen: Set<TaskID> = [taskID]
    while let origin = splitOrigin(of: current), seen.insert(origin).inserted {
      current = origin
    }
    return current
  }

  /// All the steps of the piece of work `taskID` belongs to, the first task included, in the order they were
  /// captured. A task that is no step and has none is alone.
  public func steps(of taskID: TaskID) -> [TaskID] {
    let root = splitRoot(of: taskID)
    return order.filter { splitRoot(of: $0) == root }
  }
}
