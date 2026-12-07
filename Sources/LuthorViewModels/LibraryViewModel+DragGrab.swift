import LuthorDomain

extension LibraryViewModel {
  /// A task of the day calendar, or a candidate, starts to be dragged.
  public func beginDrag(task taskID: TaskID) {
    draggedTaskID = taskID
    draggedBlockID = nil
    dayModel.dragGrab = nil
  }

  /// A block of untracked time starts to be dragged.
  public func beginDrag(block blockID: BlockID) {
    draggedTaskID = nil
    draggedBlockID = blockID
    dayModel.dragGrab = nil
  }

  /// The minute the dragged block would start at with the pointer at `pointer`: the block stays where it was held,
  /// so picking it up in the middle does not move its top to the pointer. The distance from the top is measured at
  /// the first call of a drag, while the block is still where it was; a candidate has none.
  public func landingMinute(forPointer pointer: Int) -> Int {
    guard draggedTaskID != nil || draggedBlockID != nil else { return pointer }
    if dayModel.dragGrab == nil { dayModel.dragGrab = grab(atPointer: pointer) }
    return max(pointer - (dayModel.dragGrab ?? 0), 0)
  }

  /// The drag is over: nothing is held any more.
  public func endDrag() {
    draggedTaskID = nil
    draggedBlockID = nil
    dayModel.dragGrab = nil
  }

  private func grab(atPointer pointer: Int) -> Int {
    let start: Int
    let length: Int
    if let taskID = draggedTaskID, let slot = planSlots.first(where: { $0.entry.task.id == taskID }) {
      (start, length) = (slot.start, slot.end - slot.start)
    } else if let blockID = draggedBlockID, let block = plan.blocks.first(where: { $0.id == blockID }) {
      (start, length) = (block.start, block.end - block.start)
    } else {
      return 0
    }
    return min(max(pointer - start, 0), length)
  }
}
