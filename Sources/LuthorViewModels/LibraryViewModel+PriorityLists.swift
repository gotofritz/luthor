import LuthorDomain

/// The list of one picked priority in the priorities view; `nil` is the list of the tasks with no priority.
public struct PriorityGroup: Equatable, Sendable, Identifiable {
  public let priority: Priority?
  public let tasks: [TaskItem]

  public var id: String { priority?.rawValue ?? "none" }
}

extension LibraryViewModel {
  /// The lists the priorities view shows, one for each priority picked, the most urgent first and no priority
  /// last. A priority with no task still has its list, which takes new ones.
  public var priorityGroups: [PriorityGroup] {
    Self.priorityRows.filter { selectedPriorities.contains($0) }.map { priority in
      let listed = tasks.filter { $0.priority == priority }
      return PriorityGroup(priority: priority, tasks: listed)
    }
  }

  /// The id of the one list the priorities view shows, whatever priorities are picked.
  public static let prioritiesListID = "priorities"

  /// The id the width of the column that picks the priorities is kept under; apart from `prioritiesListID`, so
  /// resizing the list does not resize the picker.
  public static let priorityPickerColumnID = "priority-picker"

  /// The tasks of every priority picked as one list: by priority, the most urgent first, until a header sorts
  /// them all together.
  public var priorityList: [TaskItem] {
    sorted(priorityGroups.flatMap(\.tasks), inList: Self.prioritiesListID)
  }

  /// Starts a new task with `priority` (or none) from the bottom of that priority's list. The task goes to no
  /// project, so it starts with no estimate; a task begun before is dropped. Nothing is written before OK.
  public func addTask(withPriority priority: Priority?) {
    var item = beginLooseTask()
    item.card.priority = priority
    item.priorityEdited = true
    newItem = item
  }

  /// Starts a new task planned for the day Today shows, from the plus button above its hour grid. The task goes
  /// to no project; a task begun before is dropped. Nothing is written before OK.
  public func addTaskOnShownDay() {
    addTask(plannedFor: planDate)
  }

  /// Starts a new task planned for the day picked in the Calendar view, from the plus button above its tasks;
  /// nothing starts while no day is picked.
  public func addTaskOnCalendarDay() {
    guard let calendarDate else { return }
    addTask(plannedFor: calendarDate)
  }

  private func addTask(plannedFor day: CalendarDate) {
    var item = beginLooseTask()
    item.card.scheduled = day
    newItem = item
  }

  /// A draft of a task in no project, with the card closed that was open and no task picked.
  private func beginLooseTask() -> NewItemDraft {
    selection = nil
    editingCard = nil
    projectCardOpen = false
    return makeNewItem(under: nil, kind: .task)
  }
}

extension LibraryViewModel {
  /// The date a list shows beside a task: the day it is scheduled for, else its due date.
  public func listedDate(of taskID: TaskID) -> CalendarDate? {
    scheduledDate(of: taskID) ?? dueDate(of: taskID)?.date
  }
}
