/// The button of a task's card that ticks the task: Task Done, or Done This Time for a task with a repeat rule, whose
/// occurrence it finishes without ending the task.
public enum CardDone {
  public static func title(isRepeating: Bool) -> String {
    isRepeating ? "Done This Time" : "Task Done"
  }
}
