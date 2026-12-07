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

  /// The minute the dragged block would start at with the pointer at `pointer`: the block moves by the distance the
  /// pointer travels from the first reading of the drag, while the block is still where it was, so picking it up
  /// anywhere does not move it and no reading of where the pointer is on the grid has to be exact. A candidate
  /// has no place yet and lands with its top at the pointer.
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
    if let taskID = draggedTaskID, let slot = planSlots.first(where: { $0.entry.task.id == taskID }) {
      return pointer - slot.start
    }
    if let blockID = draggedBlockID, let block = plan.blocks.first(where: { $0.id == blockID }) {
      return pointer - block.start
    }
    return 0
  }
}
