import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A series is one standing task, done many times: finishing an occurrence logs an entry (the day) and the task
// stays open, so views show one row and the card shows the history. A series with a rule is a repeat, one with
// none is what used to be "ad hoc". Monday 2026-10-19 is the day the window is launched on.

private let weekly = RepeatRule(every: 1, unit: .week)

@MainActor
@Suite("Given a series with no rule")
struct SeriesWithoutRuleFlowTests {
  @Test("finishing it three times leaves one task and three entries, which a relaunch keeps")
  func threeFinishesLeaveOneTaskAndThreeEntries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let monday = launchApp(on: url)
    monday.capture("write a blog post !b 90m")
    let post = try monday.task("write a blog post")
    monday.setMode(post, to: .multiple)

    monday.complete(post)
    launchApp(on: url, today: date("2026-10-21")).complete(post)
    launchApp(on: url, today: date("2026-10-26")).complete(post)

    let relaunched = launchApp(on: url, today: date("2026-10-27"))
    #expect(relaunched.tasks.map(\.id) == [post])
    #expect(relaunched.mode(of: post) == .multiple)
    #expect(relaunched.entries(of: post).map(\.date) == [date("2026-10-19"), date("2026-10-21"), date("2026-10-26")])
    #expect(relaunched.entries(of: post).allSatisfy { $0.isDone == true })
    relaunched.showCompleted = true
    #expect(relaunched.completedTaskIDs.isEmpty)
  }

  @Test("pulling it into the day plans it, and finishing it leaves its block on the day, done")
  func finishingItLeavesItsBlockDone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)

    library.addToPlan(post)
    #expect(library.planSlots.map(\.entry.task.id) == [post])

    library.complete(post)

    #expect(library.planSlots.isEmpty)
    #expect(library.planDone.map(\.entry.task.id) == [post])
    #expect(library.plan.candidates.isEmpty)
  }

  @Test("an occurrence done with a block on the grid has that block's start and length, a relaunch keeps them")
  func anOccurrenceHasItsBlocksTimes() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)
    library.addToPlan(post)
    let slot = try #require(library.planSlots.first)

    library.complete(post)

    let entry = try #require(launchApp(on: url).entries(of: post).first)
    #expect(entry.date == date("2026-10-19"))
    #expect(entry.start == slot.start)
    #expect(entry.minutes == slot.end - slot.start)
  }

  @Test("an occurrence done with no block has the time it was done and no duration")
  func anOccurrenceWithNoBlockHasTheTimeItWasDone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("phone the lawyer")
    let call = try library.task("phone the lawyer")
    library.setMode(call, to: .multiple)

    library.complete(call)

    let entry = try #require(library.entries(of: call).first)
    #expect((library.minuteOfDay - (entry.start ?? -10)) <= 1)
    #expect(entry.minutes == 0)
  }

  @Test("a block of it on the day's calendar stays there, done, and a relaunch keeps it")
  func theBlockStaysOnTheGridDone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)
    library.addToPlan(post)
    let block = try #require(library.planSlots.first?.blockID)
    let start = try #require(library.planSlots.first?.start)

    library.complete(post)

    #expect(library.planSlots.isEmpty)
    #expect(library.planDone.map(\.blockID) == [block])
    #expect(library.planDone.map(\.start) == [start])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    #expect(relaunched.planDone.map(\.blockID) == [block])
    #expect(relaunched.plan.candidates.isEmpty)
    relaunched.show(.review)
    #expect(relaunched.review.done.map(\.task.id) == [post])
    #expect(relaunched.review.notDone.isEmpty)
  }

  @Test("tomorrow it is a candidate again, and not left over from today")
  func tomorrowItIsACandidateAgain() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)
    library.addToPlan(post)
    library.complete(post)

    let tomorrow = launchApp(on: url, today: date("2026-10-20"))
    tomorrow.show(.today)

    #expect(tomorrow.plan.candidates.map(\.task.id) == [post])
    #expect(tomorrow.carryOver.isEmpty)
  }

  @Test("the day's review lists the occurrence done that day")
  func theReviewListsTheOccurrence() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)
    library.show(.today)
    library.addToPlan(post)

    library.complete(post)
    #expect(library.entries(of: post).count == 1)
    library.show(.review)

    #expect(library.review.done.map(\.task.id) == [post])
  }

  @Test("Undo takes the occurrence back: its entry is not ticked, and the task is on its day again")
  func undoTakesTheOccurrenceBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .multiple)
    library.addToPlan(post)
    library.complete(post)
    #expect(library.entries(of: post).count == 1)

    library.undo()

    #expect(library.entries(of: post).map(\.isDone) == [false])
    #expect(library.plan.entries.map(\.task.id) == [post])
  }
}

@MainActor
@Suite("Given a task with a weekly repeat")
struct SeriesWithRuleFlowTests {
  /// Captures "water plants" and gives it, on its card, a hard deadline today and a weekly repeat.
  private func captureRoutine(in library: LibraryViewModel) throws -> TaskID {
    library.capture("water plants")
    let task = try library.task("water plants")
    library.selection = task
    library.editCard(.task(task))
    library.saveCard(
      ofTask: task,
      TaskCardDraft(
        title: "water plants", priority: nil, estimate: nil,
        due: DueDate(date: date("2026-10-19"), isHard: true), notes: "", repeatRule: weekly))
    return task
  }

  @Test(
    "it is a series, and stopping the repeat makes it an ordinary task again",
    .scenario("repeating-tasks", "A repeat makes a series"))
  func aRepeatMakesItASeries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let task = try captureRoutine(in: library)
    #expect(library.mode(of: task) == .multiple)

    library.stopRepeating(task)

    #expect(library.mode(of: task) == .standalone)
  }

  @Test(
    "finishing it logs an entry and moves the due date a week on, in the same task",
    .scenario("repeating-tasks", "An entry is logged and the task stays open"))
  func finishingItMovesTheDueDate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    let task = try captureRoutine(in: library)

    library.complete(task)

    let relaunched = launchApp(on: url)
    #expect(relaunched.tasks.map(\.id) == [task])
    #expect(relaunched.dueDate(of: task) == DueDate(date: date("2026-10-26"), isHard: true))
    #expect(relaunched.repeatRule(of: task) == weekly)
    #expect(relaunched.entries(of: task).map(\.date) == [date("2026-10-19"), date("2026-10-26")])
    #expect(relaunched.entries(of: task).map(\.isDone) == [true, false])
  }

  @Test("finishing it late counts the next one from today", .scenario("repeating-tasks", "Finished late"))
  func finishingItLateCountsFromToday() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let task = try captureRoutine(in: launchApp(on: url))

    let late = launchApp(on: url, today: date("2026-11-04"))
    late.complete(task)

    #expect(late.dueDate(of: task) == DueDate(date: date("2026-11-09"), isHard: true))
    #expect(late.tasks.count == 1)
  }

  @Test("Skip moves the due date and the next entry on, and Stop Repeating ends the series")
  func skipAndStop() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let task = try captureRoutine(in: library)

    library.skip(task)

    #expect(library.tasks.map(\.id) == [task])
    #expect(library.dueDate(of: task)?.date == date("2026-10-26"))
    #expect(library.entries(of: task).map(\.date) == [date("2026-10-26")])

    library.stopRepeating(task)
    library.complete(task)
    #expect(library.tasks.isEmpty)
  }
}

@MainActor
@Suite("Given a standalone task converted to multiple, repeating every three months and planned for today")
struct RepeatingPlannedFlowTests {
  @Test(
    "ticking it logs an entry and plans it for the next occurrence, which a relaunch keeps",
    .scenario("repeating-tasks", "Planned for today"))
  func tickingPlansTheNextOccurrence() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("renew passport !b 30m")
    library.show(.today)
    let task = try library.task("renew passport")
    library.setMode(task, to: .multiple)
    library.setRepeat(task, to: RepeatRule(every: 3, unit: .month))
    library.addToPlan(task)
    #expect(library.scheduledDate(of: task) == date("2026-10-19"))

    library.complete(task)

    let relaunched = launchApp(on: url)
    #expect(relaunched.entries(of: task).filter { $0.isDone == true }.map(\.date) == [date("2026-10-19")])
    #expect(relaunched.scheduledDate(of: task) == date("2027-01-19"))
    #expect(relaunched.dueDate(of: task)?.date == date("2027-01-19"))
  }
}

@MainActor
@Suite("Given a standalone task done today with a block")
struct DoneTaskGoesOnFlowTests {
  @Test(
    "Add Another Block makes it a multiple task again, with the done block as its first entry, and a relaunch keeps it",
    .scenario("day-calendar", "A done task goes on"))
  func addAnotherBlockContinuesTheTask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !b 60m")
    library.show(.today)
    let report = try library.task("write report")
    library.addToPlan(report)
    library.complete(report)
    #expect(library.isCompleted(report))
    #expect(library.canAddAnotherBlock(of: report))

    library.addAnotherBlock(of: report)

    let relaunched = launchApp(on: url)
    #expect(relaunched.tasks.map(\.id) == [report])
    #expect(relaunched.mode(of: report) == .multiple)
    #expect(relaunched.entries(of: report).map(\.isDone) == [true, false])
    #expect(relaunched.entries(of: report).first?.minutes == 60)

    library.undo()
    let undone = launchApp(on: url)
    undone.showCompleted = true
    #expect(undone.isCompleted(report))
    #expect(undone.mode(of: report) == .standalone)
  }
}
