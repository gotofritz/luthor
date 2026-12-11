extension Commands {
  /// The one-off move from the copies the old model made to series, steps and blocks, as events to append: a
  /// finished copy of a repeating or ad hoc task becomes an entry of the open copy, which becomes a series; the
  /// tasks a split made become steps of the first of them that is open, which becomes a steps task; each block of
  /// untracked time still on a day is written again as a block with no task. Nothing is written for what is
  /// already migrated, so a second run finds nothing to do.
  public func migrateOldData(log: [EventEnvelope]) throws(CommandError) -> [EventEnvelope] {
    let payloads = libraryState(from: log).oldDataMigration(from: log)
    var lamport = lastLamport(of: log)
    return payloads.map { payload in
      lamport += 1
      return EventEnvelope(
        id: EventID(ids.next()), deviceID: deviceID, lamport: lamport, payload: payload, writtenAt: clock?.now())
    }
  }
}

extension LibraryState {
  /// What the migration writes; see `Commands.migrateOldData(log:)`.
  func oldDataMigration(from log: [EventEnvelope]) -> [EventPayload] {
    var touched = Set<TaskID>()
    var payloads = seriesMigration(from: log, touched: &touched)
    payloads += adHocFlagMigration(skipping: touched)
    payloads += stepsMigration(skipping: touched)
    payloads += untrackedBlockMigration(from: log)
    return payloads
  }

  // MARK: Series

  /// The open tasks that finished copies lead up to, each with those copies, oldest first. Only a task is followed,
  /// not a project (a repeating project is still copied), and only a copy that was completed itself.
  private func copyChains(from log: [EventEnvelope]) -> [(tail: TaskID, copies: [TaskID])] {
    var previousOf: [TaskID: TaskID] = [:]
    for event in log {
      switch event.payload {
      case .taskRecurred(let recurred): previousOf[recurred.next] = recurred.previous
      case .taskRecycled(let recycled): previousOf[recycled.next] = recycled.previous
      default: break
      }
    }
    var chains: [(tail: TaskID, copies: [TaskID])] = []
    for id in order {
      guard let stored = items[id], stored.status.isOpen, stored.item.kind == nil, previousOf[id] != nil else {
        continue
      }
      var copies: [TaskID] = []
      var seen: Set<TaskID> = [id]
      var current = id
      while let previous = previousOf[current], seen.insert(previous).inserted, let earlier = items[previous],
        earlier.item.kind == nil, earlier.status == .completed(with: nil)
      {
        copies.insert(previous, at: 0)
        current = previous
      }
      if !copies.isEmpty { chains.append((id, copies)) }
    }
    return chains
  }

  private func seriesMigration(from log: [EventEnvelope], touched: inout Set<TaskID>) -> [EventPayload] {
    var payloads: [EventPayload] = []
    for (tail, copies) in copyChains(from: log) {
      touched.insert(tail)
      touched.formUnion(copies)
      payloads.append(.taskModeSet(TaskModeSet(taskID: tail, mode: .series)))
      if isAdHoc(tail) { payloads.append(.taskAdHocSet(TaskAdHocSet(taskID: tail, isAdHoc: false))) }
      let notes = items[tail]?.item.notes.map(Commands.trimmed)
      for (position, copy) in copies.enumerated() {
        var text = "Done"
        if let copied = items[copy]?.item.notes.map(Commands.trimmed), !copied.isEmpty, copied != notes {
          text += " — " + copied.split(whereSeparator: { $0.isNewline }).joined(separator: "; ")
        }
        payloads += absorb(copy, into: tail, text: text, position: position, isDone: true)
      }
    }
    return payloads
  }

  /// An open task that was ad hoc and has no finished copy to collect still reads as a series by its old flag: make
  /// that the mode, and clear the flag.
  private func adHocFlagMigration(skipping touched: Set<TaskID>) -> [EventPayload] {
    order.filter { isOpen($0) && isAdHoc($0) && !touched.contains($0) }
      .flatMap { id -> [EventPayload] in
        [.taskModeSet(TaskModeSet(taskID: id, mode: .series)), .taskAdHocSet(TaskAdHocSet(taskID: id, isAdHoc: false))]
      }
  }

  // MARK: Steps

  /// The tasks a split made, grouped by the first task they were split off from, that still exist.
  private func splitFamilies() -> [[TaskID]] {
    var roots: [TaskID] = []
    var families: [TaskID: [TaskID]] = [:]
    for id in order where splitOrigins[id] != nil || splitOrigins.values.contains(id) {
      guard let stored = items[id], stored.item.kind == nil,
        stored.status.isOpen || stored.status == .completed(with: nil)
      else { continue }
      let root = splitRoot(of: id)
      if families[root] == nil { roots.append(root) }
      families[root, default: []].append(id)
    }
    return roots.compactMap { families[$0] }.filter { $0.count > 1 }
  }

  private func stepsMigration(skipping touched: Set<TaskID>) -> [EventPayload] {
    var payloads: [EventPayload] = []
    for family in splitFamilies() where touched.isDisjoint(with: family) {
      guard let survivor = family.first(where: { isOpen($0) }) else { continue }
      payloads.append(.taskModeSet(TaskModeSet(taskID: survivor, mode: .steps)))
      for (position, member) in family.enumerated() {
        let text = items[member]?.item.title ?? ""
        if member == survivor {
          payloads += ownStep(of: survivor, text: text, position: position)
        } else {
          payloads += absorb(member, into: survivor, text: text, position: position, isDone: !isOpen(member))
        }
      }
    }
    return payloads
  }

  /// The step the first task of the steps is itself, and its blocks pointing at it.
  private func ownStep(of task: TaskID, text: String, position: Int) -> [EventPayload] {
    let entryID = Self.migratedEntryID(task)
    var payloads: [EventPayload] = [
      .entrySet(
        EntrySet(
          entryID: entryID, taskID: task, text: text, isDone: false, date: nil, start: nil, minutes: nil,
          position: position))
    ]
    for placed in placedBlocks(of: task) where placed.block.entryID == nil {
      payloads.append(
        .blockSet(
          BlockSet(
            blockID: placed.block.id, contextID: placed.contextID, date: placed.date, start: placed.block.start,
            end: placed.block.end, taskID: task, title: nil, entryID: entryID)))
    }
    return payloads
  }

  // MARK: Both

  static func migratedEntryID(_ task: TaskID) -> EntryID { EntryID("migrated-" + task.rawValue) }

  private static func blockOrder(_ first: PlacedBlock, _ second: PlacedBlock) -> Bool {
    (first.date, first.block.start, first.block.id.rawValue) < (
      second.date, second.block.start, second.block.id.rawValue
    )
  }

  private func placedBlocks(of task: TaskID) -> [PlacedBlock] {
    dayBlocks.values.filter { $0.block.taskID == task }
      .sorted(by: Self.blockOrder)
  }

  /// Makes `member` an entry of `survivor` at `position`, moves its blocks over (ticked ones stay ticked) and deletes
  /// it. A finished member's entry has the day it was done on, and the start and length of its block that day, else the
  /// minutes typed for it.
  private func absorb(_ member: TaskID, into survivor: TaskID, text: String, position: Int, isDone: Bool)
    -> [EventPayload]
  {
    let entryID = Self.migratedEntryID(member)
    let day = isDone ? completedDays[member] : nil
    let blocks = placedBlocks(of: member)
    let onTheDay = day.flatMap { day in blocks.first { $0.date == day } }
    let minutes = onTheDay.map { $0.block.end - $0.block.start } ?? day.flatMap { typedMinutes(of: member, on: $0) }
    var payloads: [EventPayload] = [
      .entrySet(
        EntrySet(
          entryID: entryID, taskID: survivor, text: text, isDone: isDone, date: day, start: onTheDay?.block.start,
          minutes: minutes, position: position))
    ]
    for placed in blocks {
      let blockID = BlockID("migrated-" + placed.block.id.rawValue)
      payloads.append(
        .blockSet(
          BlockSet(
            blockID: blockID, contextID: placed.contextID, date: placed.date, start: placed.block.start,
            end: placed.block.end, taskID: survivor, title: nil, entryID: entryID)))
      if placed.block.isDone { payloads.append(.blockTicked(BlockTicked(blockID: blockID, isDone: true))) }
    }
    payloads.append(.taskDeleted(TaskDeleted(taskID: member)))
    return payloads
  }

  // MARK: Untracked blocks

  private func untrackedBlockMigration(from log: [EventEnvelope]) -> [EventPayload] {
    var old = Set<BlockID>()
    var rewritten = Set<BlockID>()
    for event in log {
      switch event.payload {
      case .dayBlockSet(let set): old.insert(set.blockID)
      case .blockSet(let set): rewritten.insert(set.blockID)
      default: break
      }
    }
    return dayBlocks.values
      .filter { $0.block.taskID == nil && old.contains($0.block.id) && !rewritten.contains($0.block.id) }
      .sorted(by: Self.blockOrder)
      .map {
        .blockSet(
          BlockSet(
            blockID: $0.block.id, contextID: $0.contextID, date: $0.date, start: $0.block.start, end: $0.block.end,
            taskID: nil, title: $0.block.title))
      }
  }
}
