import LuthorDomain

/// Adding an item from the plus button of a column: the item is edited on a card in the column after it, and
/// nothing is written before OK.
extension LibraryViewModel {
  /// Starts a new item in the column that lists the children of `parentID`, or the top-level projects for
  /// `nil`. The columns after that one close, so the card of the new item is the next column. Pressing the plus
  /// of the column whose item is being edited already keeps what was typed.
  public func beginNewItem(under parentID: TaskID?, kind: NewItemKind) {
    let kept = newItem
    if let parentID {
      open(.project(parentID))
    } else {
      deselectColumn(of: nil)
    }
    if let kept, kept.parentID == parentID {
      newItem = kept
    } else {
      newItem = makeNewItem(under: parentID, kind: kind)
    }
  }

  /// A draft of an item to add under `parentID`, with the defaults its place gives a task and a project.
  func makeNewItem(under parentID: TaskID?, kind: NewItemKind) -> NewItemDraft {
    var item = NewItemDraft(
      parentID: parentID, kind: kind, taskDefaults: state.defaults(forNewTaskUnder: parentID),
      projectDefaults: state.defaults(forNewProjectUnder: parentID, in: currentContext))
    newItemsStarted += 1
    item.number = newItemsStarted
    return item
  }

  /// Sets the title typed on the card of the new item, which the column shows as it goes.
  public func setNewItemTitle(_ title: String) {
    newItem?.card.title = title
  }

  /// Changes the new item into a task or a project of another kind. The priority and estimate follow the kind,
  /// a task's defaults or none, unless the user set them.
  public func setNewItemKind(_ kind: NewItemKind) {
    newItem?.kind = kind
    newItem?.applyKindDefaults()
  }

  /// Files the new item under `projectID` (`nil` for no project), as picked on its card. The estimate follows
  /// the project unless the user set it; the priority stays as set.
  public func setNewItemProject(_ projectID: TaskID?) {
    guard var item = newItem, item.parentID != projectID else { return }
    item.parentID = projectID
    item.taskDefaults = state.defaults(forNewTaskUnder: projectID)
    item.applyKindDefaults()
    newItem = item
  }

  /// Sets the priority on the card of the new item, which then stays as set when the kind changes. Setting
  /// what the card holds already is not an edit.
  public func setNewItemPriority(_ priority: Priority?) {
    guard let item = newItem, item.card.priority != priority else { return }
    newItem?.card.priority = priority
    newItem?.priorityEdited = true
  }

  /// Sets the estimate on the card of the new item, which then stays as set when the kind changes. Setting
  /// what the card holds already is not an edit.
  public func setNewItemEstimate(_ estimate: Int?) {
    guard let item = newItem, item.card.estimate != estimate else { return }
    newItem?.card.estimate = estimate
    newItem?.estimateEdited = true
  }

  /// Drops the new item without writing anything.
  public func cancelNewItem() {
    newItem = nil
  }

  /// Makes the new item as the card says, in one write, and shows it: a task is selected, a project opened.
  /// A blank title writes nothing and keeps the card open.
  public func saveNewItem(_ card: TaskCardDraft) {
    guard let item = newItem, !card.title.allSatisfy(\.isWhitespace) else { return }
    let contextID = currentContext
    let day = clock()
    // A drawn task starts where it was drawn. Any other task planned for today takes the time now, or the next
    // gap, like Do Today; any other day has no time.
    let start =
      item.kind == .task && item.startMinute != nil
      ? item.startMinute
      : item.kind == .task && card.scheduled == day ? firstGap(estimate: card.estimate, on: day) : nil
    let events = perform { (log) throws(CommandError) in
      var events = try createEvents(for: item, titled: card.title, contextID: contextID, today: day, log: log)
      guard let itemID = events.createdItemID else { return events }
      events += try cardEvents(of: itemID, card, log: log + events)
      if item.kind == .task, let scheduled = card.scheduled {
        if let start {
          events += try commands.setStart(taskID: itemID, on: scheduled, minute: start, log: log + events)
        } else {
          events += try commands.schedule(taskID: itemID, on: scheduled, log: log + events)
        }
      }
      return events
    }
    guard errorMessage == nil, let created = events.createdItemID else { return }
    newItem = nil
    switch item.kind {
    case .task:
      if tasks.contains(where: { $0.id == created }) { selection = created }
    case .project:
      open(.project(created))
    }
  }

  private func createEvents(
    for item: NewItemDraft, titled title: String, contextID: ContextID, today: CalendarDate, log: [EventEnvelope]
  ) throws(CommandError) -> [EventEnvelope] {
    switch item.kind {
    case .task:
      if let parentID = item.parentID {
        return try commands.capture(title: title, into: parentID, today: today, log: log)
      }
      return try commands.capture(title: title, in: contextID, today: today, log: log)
    case .project(let kind):
      if let parentID = item.parentID {
        return try commands.createProject(title: title, kind: kind, under: parentID, today: today, log: log)
      }
      return try commands.createProject(title: title, kind: kind, in: contextID, today: today, log: log)
    }
  }
}

extension [EventEnvelope] {
  /// The item the first capture among these events made.
  fileprivate var createdItemID: TaskID? {
    for case .taskCaptured(let captured) in map(\.payload) { return captured.taskID }
    return nil
  }
}
