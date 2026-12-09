extension LibraryState {
  /// Applies the events that make a task repeat and make its next occurrence; any other event changes nothing.
  mutating func applyRepeat(_ payload: EventPayload) {
    switch payload {
    case .taskRepeatSet(let set):
      setRepeat(set)
    case .taskRecurred(let recurred):
      recur(recurred)
    case .taskAdHocSet(let set):
      setAdHoc(set)
    case .taskRecycled(let recycled):
      recycle(recycled)
    default:
      break
    }
  }

  /// Ignores an item that is not open. Completing a task keeps its rule, as it does its due date, so the next
  /// occurrence can copy it.
  private mutating func setRepeat(_ set: TaskRepeatSet) {
    guard requireOpen(set.taskID) else { return }
    repeatRules[set.taskID] = set.rule
  }

  /// Makes the open task `recurred.next` out of `recurred.previous`, which is open or completed: in its parent
  /// if that is open and in its context, else loose, with its due date, tags and rule. Ignores a task `next`
  /// that exists already, so two devices completing the same task make one next one, and a `previous` that
  /// does not exist.
  private mutating func recur(_ recurred: TaskRecurred) {
    guard copyTask(recurred.previous, as: recurred.next, createdOn: nil, keepingDueDates: false) else {
      return ignore(.alreadyExists)
    }
    let previous = dueDates[recurred.previous]
    dueDates[recurred.next] = DueDate(date: recurred.due, isHard: previous?.isHard ?? false, minute: previous?.minute)
  }

  /// Ignores an item that is not open.
  private mutating func setAdHoc(_ set: TaskAdHocSet) {
    guard requireOpen(set.taskID) else { return }
    if set.isAdHoc { adHocTasks.insert(set.taskID) } else { adHocTasks.remove(set.taskID) }
  }

  /// Makes the open task `recycled.next` out of `recycled.previous`, with no due date. Ignores a task `next` that
  /// exists already and a `previous` that does not.
  private mutating func recycle(_ recycled: TaskRecycled) {
    let made = copyTask(recycled.previous, as: recycled.next, createdOn: nil, keepingDueDates: false)
    if !made { ignore(.alreadyExists) }
  }

  /// Whether the task is ad hoc: no schedule, and a new one in the pool each time it is done.
  public func isAdHoc(_ taskID: TaskID) -> Bool {
    adHocTasks.contains(taskID)
  }

  /// How the task repeats; `nil` if it does not.
  public func repeatRule(of taskID: TaskID) -> RepeatRule? {
    repeatRules[taskID]
  }

  /// Whether an item with this ID was ever captured or made by a repeat, open, completed or dropped.
  func wasEverTask(_ taskID: TaskID) -> Bool {
    captureOrder[taskID] != nil
  }
}
