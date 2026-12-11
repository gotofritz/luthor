// Blocks: a stretch of a day that points at a task, or at none. In its own file (SwiftLint file_length) rather than
// suppressed.
extension LibraryState {
  /// Applies the events that put a block on a day, take it off and tick it; any other event changes nothing.
  mutating func applyBlock(_ payload: EventPayload) {
    switch payload {
    case .dayBlockSet(let block):
      setBlock(
        BlockSet(
          blockID: block.blockID, contextID: block.contextID, date: block.date, start: block.start, end: block.end,
          taskID: nil, title: block.title), requiresContext: false)
    case .blockSet(let block):
      setBlock(block, requiresContext: true)
    case .dayBlockRemoved(let removed):
      dayBlocks.removeValue(forKey: removed.blockID)
    case .blockRemoved(let removed):
      dayBlocks.removeValue(forKey: removed.blockID)
    case .blockTicked(let ticked):
      tick(ticked)
    default:
      break
    }
  }

  /// Ignores a block whose times do not make a stretch within one day, one of a context that does not exist, and
  /// one for a task that is not in the context. A task done or dropped since keeps its blocks (a rebuilt log writes a
  /// task already finished before the block). Setting a block again keeps whether it is ticked.
  private mutating func setBlock(_ block: BlockSet, requiresContext: Bool) {
    guard DayHours(start: block.start, end: block.end).isValid else { return ignore(.invalidPlacement) }
    if requiresContext, !hasContext(block.contextID) { return ignore(.contextMissing) }
    if let taskID = block.taskID {
      guard items[taskID] != nil else { return ignore(.itemMissing) }
      guard items[taskID]?.item.contextID == block.contextID else { return ignore(.invalidPlacement) }
    }
    dayBlocks[block.blockID] = PlacedBlock(
      contextID: block.contextID, date: block.date,
      block: DayBlock(
        id: block.blockID, title: block.title ?? "", start: block.start, end: block.end, taskID: block.taskID,
        isDone: dayBlocks[block.blockID]?.block.isDone ?? false, entryID: block.entryID))
  }

  /// Ignores a block that is not on any day.
  private mutating func tick(_ ticked: BlockTicked) {
    guard let placed = dayBlocks[ticked.blockID] else { return ignore(.itemMissing) }
    let block = placed.block
    dayBlocks[ticked.blockID] = PlacedBlock(
      contextID: placed.contextID, date: placed.date,
      block: DayBlock(
        id: block.id, title: block.title, start: block.start, end: block.end, taskID: block.taskID,
        isDone: ticked.isDone, entryID: block.entryID))
  }

  /// Takes the blocks of the tasks off their days, for tasks that are deleted or taken to another context.
  mutating func forgetBlocks(of taskIDs: some Collection<TaskID>) {
    let gone = Set(taskIDs)
    dayBlocks = dayBlocks.filter { $0.value.block.taskID.map { !gone.contains($0) } ?? true }
  }

  /// The events that put the blocks that stand on their days, with a tick for each one done, for a compaction to
  /// write again. Moving a task to another context takes its blocks, which the events that set them do not say.
  public var standingBlockEvents: [EventPayload] {
    let placed = dayBlocks.values.sorted {
      ($0.date, $0.block.start, $0.block.id.rawValue) < ($1.date, $1.block.start, $1.block.id.rawValue)
    }
    return placed.flatMap { place -> [EventPayload] in
      let block = place.block
      let set = BlockSet(
        blockID: block.id, contextID: place.contextID, date: place.date, start: block.start, end: block.end,
        taskID: block.taskID, title: block.title.isEmpty ? nil : block.title, entryID: block.entryID)
      return [.blockSet(set)] + (block.isDone ? [.blockTicked(BlockTicked(blockID: block.id, isDone: true))] : [])
    }
  }

  /// The untracked blocks the context has on that day, earliest first.
  public func blocks(in contextID: ContextID, on date: CalendarDate) -> [DayBlock] {
    placedBlocks(in: contextID, on: date).filter { $0.taskID == nil }
  }

  /// The blocks of tasks the context has on that day, earliest first.
  func taskBlocks(in contextID: ContextID, on date: CalendarDate) -> [DayBlock] {
    placedBlocks(in: contextID, on: date).filter { $0.taskID != nil }
  }

  private func placedBlocks(in contextID: ContextID, on date: CalendarDate) -> [DayBlock] {
    dayBlocks.values.filter { $0.contextID == contextID && $0.date == date }.map(\.block)
      .sorted { ($0.start, $0.id.rawValue) < ($1.start, $1.id.rawValue) }
  }

  /// The blocks the task has on `date`, earliest first.
  public func blocks(of taskID: TaskID, on date: CalendarDate) -> [DayBlock] {
    dayBlocks.values.filter { $0.date == date && $0.block.taskID == taskID }.map(\.block)
      .sorted { ($0.start, $0.id.rawValue) < ($1.start, $1.id.rawValue) }
  }

  /// Every block of the task, on whatever day, earliest day first.
  public func blocks(of taskID: TaskID) -> [(date: CalendarDate, block: DayBlock)] {
    dayBlocks.values.filter { $0.block.taskID == taskID }.map { ($0.date, $0.block) }
      .sorted { ($0.date, $0.block.start, $0.block.id.rawValue) < ($1.date, $1.block.start, $1.block.id.rawValue) }
  }

  /// The context, day and block with this ID; `nil` if there is none.
  public func block(_ blockID: BlockID) -> BlockPlace? {
    dayBlocks[blockID].map { BlockPlace(contextID: $0.contextID, date: $0.date, block: $0.block) }
  }
}

/// A block with the context and day it is on.
public struct BlockPlace: Equatable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  public let block: DayBlock
}
