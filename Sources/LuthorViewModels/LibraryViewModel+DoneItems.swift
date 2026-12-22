import LuthorDomain

/// A request that Today's candidates list scroll a task's row into view. A new request is a different value, even for
/// the same task, so asking twice scrolls twice.
public struct ListScroll: Equatable, Sendable {
  public let taskID: TaskID
  let serial: Int
}

extension LibraryViewModel {
  /// Whether the candidates list of Today ends with the tasks done on the day shown. On to begin with; kept per device.
  public var showDoneItems: Bool { browserModel.showDoneItems }

  /// Called with the choice of Show done items after a header changes it, for the app to keep it per device.
  public var onShowDoneItemsChanged: ((Bool) -> Void)? {
    get { browserModel.onShowDoneItemsChanged }
    set { browserModel.onShowDoneItemsChanged = newValue }
  }

  /// Sets Show done items and tells the app to keep it.
  public func setShowDoneItems(_ shows: Bool) {
    browserModel.showDoneItems = shows
    onShowDoneItemsChanged?(shows)
  }

  /// The tasks done on the day shown, one row each, for the Done section of the candidates list; none while Show
  /// done items is off.
  public var doneItems: [PlanEntry] {
    guard showDoneItems else { return [] }
    let fallback = observing { $0.settings(for: currentContext).defaultEstimateMinutes }
    return plan.doneItems.map {
      PlanEntry(task: $0, minutes: $0.estimate ?? fallback, isUnestimated: $0.estimate == nil, reason: "Done")
    }
  }

  /// The row the list is asked to scroll into view, `nil` until a task is selected from outside the list.
  public var listScroll: ListScroll? { selectionModel.listScroll }

  /// Asks the list to show a task's row: a task selected on the hour grid.
  func requestListScroll(to taskID: TaskID) {
    selectionModel.listScroll = ListScroll(taskID: taskID, serial: (selectionModel.listScroll?.serial ?? 0) + 1)
  }
}
