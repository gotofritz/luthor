/// Who a task was handed to, since when, and when it comes back to the candidates.
public struct Delegation: Equatable, Sendable, Codable {
  public let person: String
  /// The day it was handed over.
  public let since: CalendarDate
  /// The day it comes back; `nil` until it is reclaimed.
  public let followUpDate: CalendarDate?

  public init(to person: String, since: CalendarDate, followUpDate: CalendarDate?) {
    self.person = person
    self.since = since
    self.followUpDate = followUpDate
  }

  /// Whether the follow-up date has come on `today`. With no follow-up date it never does.
  public func isFollowUpDue(on today: CalendarDate) -> Bool {
    followUpDate.map { $0 <= today } ?? false
  }
}

/// One context's plan for one day: the key of its manual order.
struct DayKey: Hashable, Sendable, Codable {
  let contextID: ContextID
  let date: CalendarDate
}

/// When a planned task starts, and the day that was set for.
struct TaskStart: Equatable, Sendable, Codable {
  let date: CalendarDate
  let minute: Int
}

/// A stretch of a day, minutes after midnight: a block of a task (`taskID`), or an untracked block such as lunch.
public struct DayBlock: Equatable, Identifiable, Sendable, Codable {
  public let id: BlockID
  /// What an untracked block is called; a block of a task shows the task's title and keeps this empty.
  public let title: String
  public let start: Int
  public let end: Int
  /// The task the block is for; `nil` for an untracked block.
  public let taskID: TaskID?
  /// Whether the block is ticked as done, which locks it in its place.
  public let isDone: Bool
  /// The step or occurrence of the task the block is for, if it points at one.
  public let entryID: EntryID?
  /// Whether the block's length was set by hand, so the task's estimate does not set it.
  public let isSizedByHand: Bool

  public init(
    id: BlockID, title: String, start: Int, end: Int, taskID: TaskID? = nil, isDone: Bool = false,
    entryID: EntryID? = nil, isSizedByHand: Bool = false
  ) {
    self.id = id
    self.title = title
    self.start = start
    self.end = end
    self.taskID = taskID
    self.isDone = isDone
    self.entryID = entryID
    self.isSizedByHand = isSizedByHand
  }

  /// The block at other times.
  public func timed(start: Int, end: Int) -> DayBlock {
    DayBlock(
      id: id, title: title, start: start, end: end, taskID: taskID, isDone: isDone, entryID: entryID,
      isSizedByHand: isSizedByHand)
  }
}

/// A block with the context and day it is on.
struct PlacedBlock: Equatable, Sendable, Codable {
  let contextID: ContextID
  let date: CalendarDate
  let block: DayBlock
}

/// A task in a day's plan, or a candidate for it, with the minutes it counts for and why it sits there.
public struct PlanEntry: Equatable, Sendable {
  public let task: TaskItem
  /// Minutes it counts for: its estimate, or the default estimate while it has none.
  public let minutes: Int
  /// Whether `minutes` is the default estimate, not one the task was given.
  public let isUnestimated: Bool
  /// What put it here: the order the user chose, or the rule that suggested it.
  public let reason: String
  /// The minute after midnight it was told to start at; `nil` while it follows the tasks before it.
  public let start: Int?
  /// The task's blocks on the day, earliest first. With any, the task stands in them and not as one stretch as long
  /// as its estimate.
  public let blocks: [DayBlock]
  /// How many of the task's entries unticked and dated the day have no block: each is a stretch as long as the
  /// estimate, next to the blocks. A task with no block at all is one stretch, whether it has such an entry or not.
  public let unplaced: Int

  public init(
    task: TaskItem, minutes: Int, isUnestimated: Bool, reason: String, start: Int? = nil, blocks: [DayBlock] = [],
    unplaced: Int = 0
  ) {
    self.task = task
    self.minutes = minutes
    self.isUnestimated = isUnestimated
    self.reason = reason
    self.start = blocks.first?.start ?? start
    self.blocks = blocks
    self.unplaced = unplaced
  }

  /// The stretches the entry draws that stand in no block and follow the plan: one for each entry with no block, and
  /// one when it has no block at all.
  var stretchCount: Int { blocks.isEmpty ? max(unplaced, 1) : unplaced }
}

/// One context's day: the tasks planned for it in order, and the tasks that could be pulled in.
public struct DayPlan: Equatable, Sendable {
  public let contextID: ContextID
  public let date: CalendarDate
  public let entries: [PlanEntry]
  public let candidates: [PlanEntry]
  /// The minute after midnight the tasks without a start of their own are laid out from.
  public let dayStart: Int
  /// The untracked blocks on the day, earliest first; tasks go round them. The blocks of tasks are the entries'.
  public let blocks: [DayBlock]
  /// The timed events imported from a calendar that fall on the day, earliest first: fixed, tasks and blocks go
  /// round them.
  public let events: [DayEvent]
  /// The imported events of whole days that cover the day.
  public let allDayEvents: [ImportedEvent]
  /// The tasks planned for the day that are done, where they were: they keep their place and cannot be moved.
  public let done: [PlanEntry]
  /// The tasks done on the day: completed on it, with a place on it, or still open with a ticked block on it; one
  /// each, completed ones first in the order they were finished. The candidates list shows them dimmed.
  public let doneItems: [TaskItem]

  public init(
    contextID: ContextID,
    date: CalendarDate,
    entries: [PlanEntry],
    candidates: [PlanEntry],
    dayStart: Int = Settings.defaultDayStart,
    blocks: [DayBlock] = [],
    events: [DayEvent] = [],
    allDayEvents: [ImportedEvent] = [],
    done: [PlanEntry] = [],
    doneItems: [TaskItem] = []
  ) {
    self.events = events
    self.allDayEvents = allDayEvents
    self.contextID = contextID
    self.date = date
    self.entries = entries
    self.candidates = candidates
    self.dayStart = dayStart
    self.blocks = blocks
    self.done = done
    self.doneItems = doneItems
  }

  /// The entries on the day, each as long as the minutes it counts for (a task with blocks as the blocks are),
  /// and never on top of another or on a block. A task with a start of its own stands there, unless something before
  /// it is in the way: it then moves to the end of that, and so does everything after it. The others follow one
  /// another in the plan's order from the day start, or from `notBefore` (the time now, on today) if that is later,
  /// in the gaps. Slots come earliest first. With `moving`, that entry
  /// is laid first at the minute `to`, as if it had been dropped there, and the others make room for it.
  public func slots(notBefore: Int = 0, moving: TaskID? = nil, to minute: Int = 0) -> [PlanSlot] {
    layout(notBefore: notBefore, moving: moving, to: minute).slots
  }

  /// The day laid out: the slots of the entries and the blocks, none on top of another. The blocks stand where
  /// they are, and the tasks go round them, unless something is being moved: `moving` (a task, at `minute`) or
  /// `movingBlock` is laid first, and everything else makes room for it, blocks included. Ticked blocks and done
  /// tasks never move, unless it is one of them that is moved: it is laid after the others, so it cannot land on one.
  public func layout(
    notBefore: Int = 0, moving: TaskID? = nil, to minute: Int = 0, movingBlock: DayBlock? = nil
  ) -> DayLayout {
    var moving = moving
    var movingBlock = movingBlock
    // Moving a task that stands in blocks moves its first block that is not ticked.
    if let id = moving, let first = entries.first(where: { $0.task.id == id })?.blocks.first(where: { !$0.isDone }) {
      movingBlock = first.timed(start: minute, end: minute + first.end - first.start)
      moving = nil
    }
    var packer = Packer()
    // A finished block of a task that is dragged is laid as the block moving, not as one that stays.
    let draggedFinished = movingBlock.flatMap { $0.isDone && $0.taskID != nil ? $0.id : nil }
    var locked = done.filter { draggedFinished == nil || $0.blocks.first?.id != draggedFinished }
      .map { packer.slot($0, from: $0.start ?? dayStart, blockID: $0.blocks.first?.id) }
    for entry in entries {
      for block in entry.blocks where block.isDone && block.id != draggedFinished {
        locked.append(packer.slot(entry, from: block.start, length: block.end - block.start, blockID: block.id))
      }
    }
    let tickedBlocks = blocks.filter(\.isDone).map { packer.block($0, from: $0.start) }
    events.forEach { packer.reserve(start: $0.start, end: $0.end) }
    let own = entries
    let moved = own.first { $0.task.id == moving }.map { packer.slot($0, from: minute) }
    let draggedUntracked = movingBlock.flatMap { $0.taskID == nil ? $0 : nil }.map { packer.block($0, from: $0.start) }
    let draggedOfTask = movingBlock.flatMap { block in
      (own + done).first { $0.task.id == block.taskID }.map {
        packer.slot($0, from: block.start, length: block.end - block.start, blockID: block.id)
      }
    }
    let resident = blocks.filter { $0.id != movingBlock?.id && !$0.isDone }
      .sorted { $0.start < $1.start }
      .map { packer.block($0, from: $0.start) }
    let fixedSlots = fixedStretches(excluding: moving, movingBlock: movingBlock)
      .map { packer.slot($0.entry, from: $0.start, length: $0.length, blockID: $0.blockID) }
    var cursor = max(dayStart, notBefore)
    var flowing: [PlanSlot] = []
    for entry in own where entry.task.id != moving {
      // The first stretch of a task with no block stands at its start, if it has one; the others follow the plan.
      let first = entry.blocks.isEmpty && entry.start != nil ? 1 : 0
      for extra in first..<entry.stretchCount {
        let placed = packer.slot(entry, from: cursor, length: entry.minutes, extra: extra)
        flowing.append(placed)
        cursor = placed.end
      }
    }
    let dragged = draggedOfTask.map { [$0] } ?? []
    return DayLayout(
      slots: (fixedSlots + flowing + (moved.map { [$0] } ?? []) + (draggedFinished == nil ? dragged : []))
        .sorted { $0.start < $1.start },
      blocks: (tickedBlocks + resident + (draggedUntracked.map { [$0] } ?? [])).sorted { $0.start < $1.start },
      events: events,
      done: (locked + (draggedFinished == nil ? [] : dragged)).sorted { $0.start < $1.start })
  }

  /// A stretch of the day that stands where it was put: a task's block, or the start a task was given before blocks.
  private struct Stretch {
    let start: Int
    let order: Int
    let entry: PlanEntry
    let length: Int?
    let blockID: BlockID?
  }

  /// The stretches that are not ticked and have a start of their own, earliest first.
  private func fixedStretches(excluding moving: TaskID?, movingBlock: DayBlock?) -> [Stretch] {
    var fixed: [Stretch] = []
    for (offset, entry) in entries.enumerated() where entry.task.id != moving {
      if entry.blocks.isEmpty {
        if let start = entry.start {
          fixed.append(Stretch(start: start, order: offset, entry: entry, length: nil, blockID: nil))
        }
      } else {
        for block in entry.blocks where !block.isDone && block.id != movingBlock?.id {
          fixed.append(
            Stretch(start: block.start, order: offset, entry: entry, length: block.end - block.start, blockID: block.id)
          )
        }
      }
    }
    return fixed.sorted { ($0.start, $0.order) < ($1.start, $1.order) }
  }
}

/// Lays stretches on a day one after another, each pushed past what is already there.
private struct Packer {
  private var taken: [(start: Int, end: Int)] = []

  private mutating func place(length: Int, from first: Int) -> Int {
    var start = first
    while let clash = taken.first(where: { $0.start < start + length && $0.end > start }) {
      start = clash.end
    }
    taken.append((start: start, end: start + length))
    return start
  }

  /// Holds a stretch that does not move for anything: what is laid after goes round it.
  mutating func reserve(start: Int, end: Int) {
    taken.append((start: start, end: end))
  }

  mutating func slot(
    _ entry: PlanEntry, from first: Int, length: Int? = nil, blockID: BlockID? = nil, extra: Int = 0
  ) -> PlanSlot {
    let length = length ?? entry.blocks.first.map { $0.end - $0.start } ?? entry.minutes
    let start = place(length: length, from: first)
    return PlanSlot(entry: entry, start: start, end: start + length, blockID: blockID, extra: extra)
  }

  mutating func block(_ block: DayBlock, from first: Int) -> DayBlock {
    let length = block.end - block.start
    let start = place(length: length, from: first)
    return block.timed(start: start, end: start + length)
  }
}

/// A day laid out: where the planned tasks and the untracked blocks stand, earliest first.
public struct DayLayout: Equatable, Sendable {
  public let slots: [PlanSlot]
  public let blocks: [DayBlock]
  /// The imported events of the day, which never move.
  public let events: [DayEvent]
  /// The done tasks and the ticked blocks of tasks, where they stand; they never move.
  public let done: [PlanSlot]
}

/// A planned task at its place in the day: minutes after midnight.
public struct PlanSlot: Equatable, Sendable {
  public let entry: PlanEntry
  public let start: Int
  public let end: Int
  /// The block of the task this slot is; `nil` for a task that follows the plan, as long as its estimate.
  public let blockID: BlockID?
  /// Which of the task's stretches that are in no block this is, counting from 0.
  public let extra: Int

  public init(entry: PlanEntry, start: Int, end: Int, blockID: BlockID? = nil, extra: Int = 0) {
    self.entry = entry
    self.start = start
    self.end = end
    self.blockID = blockID
    self.extra = extra
  }

  /// What identifies the slot among the others of the day: its block, or the task (and which of its stretches).
  public var id: String {
    blockID?.rawValue ?? (extra == 0 ? entry.task.id.rawValue : "\(entry.task.id.rawValue)#\(extra)")
  }
}

/// A delegated task as the Waiting for list shows it.
public struct WaitingItem: Equatable, Sendable {
  public let task: TaskItem
  public let delegation: Delegation
  /// Whether the follow-up date has come, so the task is back among the candidates.
  public let isFollowUpDue: Bool

  public init(task: TaskItem, delegation: Delegation, isFollowUpDue: Bool) {
    self.task = task
    self.delegation = delegation
    self.isFollowUpDue = isFollowUpDue
  }
}
