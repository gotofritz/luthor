import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")

private func makeCommands() -> Commands {
  Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
}

@Suite("When entries hold the minutes a day took")
struct EntryMinutesTests {
  private let base = [
    captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
    entrySet("n1", task: "t1", "draft", done: true, on: "2026-10-19", at: 540, minutes: 30, lamport: 3),
  ]

  @Test(
    "the minutes of the entries ticked on a day are the minutes logged for it, and add to typed ones",
    .scenario("daily-review", "Entries count as logged"))
  func entriesCountAsLoggedMinutes() {
    let typed = LibraryState.replay(base + [timeLogged("t1", on: "2026-10-19", minutes: 10, lamport: 4)])

    #expect(LibraryState.replay(base).loggedMinutes(of: TaskID("t1"), on: monday) == 30)
    #expect(typed.loggedMinutes(of: TaskID("t1"), on: monday) == 40)
    #expect(typed.loggedMinutes(of: TaskID("t1"), on: tuesday) == nil)
  }

  @Test("an entry not ticked counts for nothing")
  func anUntickedEntryCountsForNothing() {
    let log = [
      captured("t1", "x", lamport: 1), entrySet("n1", task: "t1", "a", done: false, on: "2026-10-19", minutes: 30),
    ]

    #expect(LibraryState.replay(log).loggedMinutes(of: TaskID("t1"), on: monday) == nil)
  }

  @Test("the estimate history counts them over all days")
  func historyCountsEntries() {
    let log = base + [entrySet("n2", task: "t1", "polish", done: true, on: "2026-10-20", minutes: 15, lamport: 5)]

    let history = LibraryState.replay(log).estimateHistory(ofTask: TaskID("t1"))

    #expect(history == EstimateHistory(estimatedMinutes: 60, loggedMinutes: 45, taskCount: 1))
  }

  @Test("typing the day's total writes only what the entries do not already hold")
  func typingTheTotal() throws {
    let events = try makeCommands().logTime(taskID: TaskID("t1"), on: monday, minutes: 45, log: base)

    #expect(LibraryState.replay(base + events).loggedMinutes(of: TaskID("t1"), on: monday) == 45)
    let less = try makeCommands().logTime(taskID: TaskID("t1"), on: monday, minutes: 20, log: base)
    #expect(LibraryState.replay(base + less).loggedMinutes(of: TaskID("t1"), on: monday) == 30)
  }
}

@Suite("When the review of a day lists its ended blocks")
struct EndedBlocksTests {
  private let log = [
    captured("t1", "write report", lamport: 1), captured("t2", "call bank", lamport: 2),
    scheduled("t1", on: "2026-10-19", lamport: 3), scheduled("t2", on: "2026-10-19", lamport: 4),
    taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 5),
    taskBlockSet("b2", task: "t2", 600, 660, on: "2026-10-19", lamport: 6),
    taskBlockSet("b3", task: "t2", 720, 780, on: "2026-10-19", lamport: 7),
    untrackedBlockSet("lunch", "Lunch", 660, 720, on: "2026-10-19", lamport: 8),
  ]

  @Test(
    "on a day gone by every block of a task not ticked is listed, with the default outcome, and no untracked one",
    .scenario("daily-review", "A day gone by"))
  func aDayGoneBy() {
    let review = LibraryState.replay(log).dayReview(for: .default, on: monday, today: tuesday)

    #expect(review.endedBlocks.map(\.block.id) == [BlockID("b1"), BlockID("b2"), BlockID("b3")])
    #expect(review.endedBlocks.map(\.outcome) == [.finished, .finished, .finished])
  }

  @Test("today only the blocks that ended by the time now are listed", .scenario("daily-review", "Today"))
  func today() {
    let review = LibraryState.replay(log).dayReview(for: .default, on: monday, today: monday, nowMinute: 650)

    #expect(review.endedBlocks.map(\.block.id) == [BlockID("b1")])
    #expect(LibraryState.replay(log).dayReview(for: .default, on: monday, today: monday).endedBlocks.isEmpty)
  }

  @Test("a ticked block is not listed, and a day to come has none")
  func tickedAndFuture() {
    let ticked = log + [blockTicked("b1", lamport: 9)]

    #expect(LibraryState.replay(ticked).dayReview(for: .default, on: monday, today: tuesday).endedBlocks.count == 2)
    #expect(
      LibraryState.replay(log).dayReview(for: .default, on: monday, today: date("2026-10-18")).endedBlocks.isEmpty)
  }

  @Test(
    "a multiple task with a ticked entry is done for the day, and its last block still defaults to Done for now",
    .scenario("daily-review", "A series ticked that day"))
  func stepsAreDoneForTheDay() throws {
    let steps = [
      captured("t1", "plan trip", lamport: 1), modeSet("t1", .multiple, lamport: 2),
      entrySet("n1", task: "t1", "flights", done: false, lamport: 3),
      entrySet("n2", task: "t1", "hotel", done: false, lamport: 4), scheduled("t1", on: "2026-10-19", lamport: 5),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", entry: "n1", lamport: 6),
      taskBlockSet("b2", task: "t1", 600, 660, on: "2026-10-19", entry: "n2", lamport: 7),
    ]
    let before = LibraryState.replay(steps).dayReview(for: .default, on: monday, today: tuesday)
    #expect(before.endedBlocks.map(\.outcome) == [.doneForNow, .doneForNow])

    let confirmed = try makeCommands().confirmBlock(BlockID("b1"), log: steps)

    let after = LibraryState.replay(steps + confirmed).dayReview(for: .default, on: monday, today: tuesday)
    #expect(after.done.map(\.task.id) == [TaskID("t1")])
    #expect(after.notDone.isEmpty)
    #expect(after.done.first?.loggedMinutes == 60)
    #expect(after.endedBlocks.map(\.outcome) == [.doneForNow])
  }
}

@Suite("When an ended block is confirmed")
struct ConfirmBlockTests {
  @Test("a block of a standalone task ticks it and completes the task on the block's day")
  func standalone() throws {
    let log = [
      captured("t1", "write report", lamport: 1),
      taskBlockSet("b1", task: "t1", 540, 600, on: "2026-10-19", lamport: 2),
    ]

    let events = try makeCommands().confirmBlock(BlockID("b1"), log: log)

    let state = LibraryState.replay(log + events)
    #expect(state.block(BlockID("b1"))?.block.isDone == true)
    #expect(state.context(.default).completedTasks.map(\.item.id) == [TaskID("t1")])
  }

  @Test(
    "each of two confirmed blocks of a repeating task is ticked with its own entry and finishes an occurrence",
    .scenario("daily-review", "Several blocks of a repeating task"))
  func severalBlocksOfARepeatingTask() throws {
    let log = [
      captured("s1", "water plants", lamport: 1), dueSet("s1", on: "2026-10-19", lamport: 2),
      repeatSet("s1", RepeatRule(every: 1, unit: .week), lamport: 3),
      entrySet("n0", task: "s1", "-", done: false, on: "2026-10-19", lamport: 3),
      taskBlockSet("b1", task: "s1", 540, 570, on: "2026-10-19", entry: "n0", lamport: 4),
      taskBlockSet("b2", task: "s1", 600, 630, on: "2026-10-19", lamport: 5),
    ]
    let commands = makeCommands()

    let first = try commands.confirmBlock(BlockID("b1"), log: log)
    let second = try commands.confirmBlock(BlockID("b2"), log: log + first)

    let entries = LibraryState.replay(log + first + second).entries(of: TaskID("s1"))
    #expect(entries.filter { $0.isDone == true }.map(\.start) == [540, 600])
    #expect(entries.filter { $0.isDone != true }.map(\.date) == [date("2026-10-26")])
  }

  @Test("every confirmed block of a multiple task ticks an entry of its own, and confirming one again adds none")
  func multiple() throws {
    let log = [
      captured("s1", "water plants", lamport: 1), modeSet("s1", .multiple, lamport: 2),
      taskBlockSet("b1", task: "s1", 540, 570, on: "2026-10-19", lamport: 3),
      taskBlockSet("b2", task: "s1", 600, 630, on: "2026-10-19", lamport: 4),
    ]
    let commands = makeCommands()

    let first = try commands.confirmBlock(BlockID("b1"), log: log)
    let second = try commands.confirmBlock(BlockID("b2"), log: log + first)

    #expect(!second.isEmpty)
    #expect(LibraryState.replay(log + first + second).entries(of: TaskID("s1")).filter { $0.isDone == true }.count == 2)
    let again = try commands.confirmBlock(BlockID("b1"), log: log + first + second)
    #expect(again.isEmpty)
  }
}
