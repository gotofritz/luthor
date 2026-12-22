import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")
private let tuesday = date("2026-10-20")
private let nextTuesday = date("2026-10-27")
private let everyTuesday = RepeatRule(every: 1, unit: .week, weekdays: [.tuesday])

private let bare = [
  captured("t1", "water plants", lamport: 1), dueSet("t1", on: "2026-10-20", hard: false, lamport: 2),
]

/// A task due on Tuesday with its repeat set by the command, so it holds its next entry.
private func repeating(_ commands: Commands) throws -> [EventEnvelope] {
  bare + (try commands.setRepeat(taskID: TaskID("t1"), to: everyTuesday, today: monday, log: bare))
}

private func entries(_ log: [EventEnvelope]) -> [TaskEntry] { LibraryState.replay(log).entries(of: TaskID("t1")) }

private func dueDate(_ log: [EventEnvelope]) -> CalendarDate? {
  LibraryState.replay(log).dueDate(of: TaskID("t1"))?.date
}

@Suite("When a task repeats, its next occurrence is an entry")
struct NextOccurrenceTests {
  @Test(
    "a repeat makes an unticked entry dated the due date, with no block",
    .scenario("repeating-tasks", "A repeat makes the next entry"))
  func aRepeatMakesTheNextEntry() throws {
    let log = try repeating(Commands(deviceID: DeviceID("mac"), ids: SequentialIDs()))

    #expect(entries(log).map(\.date) == [tuesday])
    #expect(entries(log).map(\.isDone) == [false])
    #expect(LibraryState.replay(log).blocks(of: TaskID("t1")).isEmpty)
    #expect(dueDate(log) == tuesday)
  }

  @Test("setting the same repeat again adds no second entry")
  func theSameRepeatAddsNothing() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)

    #expect(try commands.setRepeat(taskID: TaskID("t1"), to: everyTuesday, today: nil, log: log).isEmpty)
  }

  @Test(
    "finishing an occurrence ticks the next entry and makes the one the rule gives",
    .scenario("repeating-tasks", "Finishing makes the next entry"))
  func finishingMakesTheNextEntry() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)

    let finished = log + (try commands.complete(taskID: TaskID("t1"), today: monday, log: log))

    #expect(entries(finished).map(\.isDone) == [true, false])
    #expect(entries(finished).map(\.date) == [monday, nextTuesday])
    #expect(dueDate(finished) == tuesday)
    #expect(LibraryState.replay(finished).context(.default).openTasks.map(\.id) == [TaskID("t1")])
  }

  @Test(
    "a block added for today takes the next entry and its date, and ticking it makes the next entry again",
    .scenario("repeating-tasks", "An extra block on the day"))
  func anExtraBlockOnTheDay() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)

    let blocked = log + (try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 630, log: log))

    #expect(entries(blocked).count == 1)
    #expect(entries(blocked).first?.date == monday)
    #expect(entries(blocked).first?.start == 600)
    #expect(dueDate(blocked) == tuesday)
    let block = try #require(LibraryState.replay(blocked).blocks(of: TaskID("t1")).first).block
    #expect(block.entryID == entries(blocked).first?.id)

    let ticked = blocked + (try commands.tickBlock(block.id, isDone: true, log: blocked))

    #expect(entries(ticked).map(\.isDone) == [true, false])
    #expect(entries(ticked).map(\.date) == [monday, tuesday])
    #expect(dueDate(ticked) == tuesday)
  }

  @Test(
    "moving the block of the next entry to another day moves the entry, and the Deadline stays",
    .scenario("repeating-tasks", "Moving the block moves the entry"))
  func movingTheBlockMovesTheEntry() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)
    let blocked = log + (try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 630, log: log))
    let wednesday = date("2026-10-21")

    let moved = blocked + (try commands.moveToDay(taskID: TaskID("t1"), to: wednesday, log: blocked))

    #expect(entries(moved).first?.date == wednesday)
    #expect(dueDate(moved) == tuesday)
  }

  @Test(
    "a block moved in the day gives its entry the new start, and an entry given another day takes its block there",
    .scenario("entries-and-steps", "A block moved"), .scenario("entries-and-steps", "An entry moved"))
  func blockAndEntryShareDayAndStart() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)
    let blocked = log + (try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 630, log: log))
    let block = try #require(LibraryState.replay(blocked).blocks(of: TaskID("t1")).first).block

    let later = blocked + (try commands.updateBlock(block.id, title: "", start: 660, end: 690, log: blocked))
    #expect(entries(later).first?.start == 660)

    let held = try #require(entries(later).first)
    let entry = TaskEntry(id: held.id, text: held.text, isDone: held.isDone, date: tuesday, start: held.start)
    let moved = later + (try commands.updateEntry(taskID: TaskID("t1"), to: entry, log: later))
    #expect(LibraryState.replay(moved).blocks(of: TaskID("t1"), on: tuesday).map(\.id) == [block.id])
    #expect(dueDate(moved) == tuesday)
  }

  @Test(
    "two blocks of a day ticked are two occurrences, with one next entry",
    .scenario("repeating-tasks", "Several in a day"))
  func severalInADay() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    var log = try repeating(commands)
    log += try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 600, end: 630, log: log)
    log += try commands.addBlock(forTask: TaskID("t1"), on: monday, start: 700, end: 730, log: log)
    let blocks = LibraryState.replay(log).blocks(of: TaskID("t1"), on: monday)

    for block in blocks { log += try commands.tickBlock(block.id, isDone: true, log: log) }

    #expect(entries(log).filter { $0.isDone == true }.compactMap(\.start).sorted() == [600, 700])
    #expect(entries(log).filter { $0.isDone == false }.map(\.date) == [tuesday])
    #expect(dueDate(log) == tuesday)
  }

  @Test("skipping an occurrence moves the next entry to the date the rule gives")
  func skippingMovesTheEntry() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)

    let skipped = log + (try commands.skip(taskID: TaskID("t1"), today: monday, log: log))

    #expect(entries(skipped).map(\.date) == [nextTuesday])
    #expect(entries(skipped).map(\.isDone) == [false])
    #expect(dueDate(skipped) == tuesday)
  }

  @Test("a due date set by hand leaves the next entry where it is")
  func theDueDateLeavesTheEntry() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = try repeating(commands)
    let thursday = date("2026-10-22")

    let moved = log + (try commands.setDue(taskID: TaskID("t1"), to: thursday, isHard: false, log: log))

    #expect(entries(moved).map(\.date) == [tuesday])
    #expect(dueDate(moved) == thursday)
  }
}
