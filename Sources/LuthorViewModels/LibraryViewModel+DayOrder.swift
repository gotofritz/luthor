import LuthorDomain

extension LibraryViewModel {
  /// Swaps a planned task with the task or block of untracked time next to it on the calendar, earlier
  /// (negative) or later (positive). Both then have a time of their own. A task at either end stays.
  public func moveInDay(_ taskID: TaskID, by offset: Int) {
    swapInDay(taskID.rawValue, by: offset)
  }

  /// The same for a slot of the calendar: its block, or its task when it has none.
  public func moveInDay(_ slot: PlanSlot, by offset: Int) {
    swapInDay(slot.id, by: offset)
  }

  /// The same for a block, of a task or untracked.
  public func moveBlockInDay(_ blockID: BlockID, by offset: Int) {
    swapInDay(blockID.rawValue, by: offset)
  }

  private struct DayItem {
    let id: String
    let isBlock: Bool
    let title: String
    let start: Int
    let end: Int
  }

  private func swapInDay(_ id: String, by offset: Int) {
    let layout = dayLayout(moving: nil, to: 0, block: nil)
    let items =
      (layout.slots.map {
        DayItem(id: $0.id, isBlock: $0.blockID != nil, title: "", start: $0.start, end: $0.end)
      }
      + layout.blocks.map { DayItem(id: $0.id.rawValue, isBlock: true, title: $0.title, start: $0.start, end: $0.end) })
      .sorted { $0.start < $1.start }
    guard let position = items.firstIndex(where: { $0.id == id }), items.indices.contains(position + offset) else {
      return
    }
    let first = items[min(position, position + offset)]
    let second = items[max(position, position + offset)]
    let day = planDate
    perform { (log) throws(CommandError) in
      var events = try restart(second, at: first.start, on: day, log: log)
      events += try restart(first, at: first.start + (second.end - second.start), on: day, log: log + events)
      return events
    }
  }

  private func restart(_ item: DayItem, at start: Int, on day: CalendarDate, log: [EventEnvelope]) throws(CommandError)
    -> [EventEnvelope]
  {
    if item.isBlock {
      return try commands.updateBlock(
        BlockID(item.id), title: item.title, start: start, end: start + (item.end - item.start), log: log)
    }
    return try commands.setStart(taskID: TaskID(item.id), on: day, minute: start, log: log)
  }
}
