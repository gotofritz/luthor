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
    monday.setMode(post, to: .series)

    monday.complete(post)
    launchApp(on: url, today: date("2026-10-21")).complete(post)
    launchApp(on: url, today: date("2026-10-26")).complete(post)

    let relaunched = launchApp(on: url, today: date("2026-10-27"))
    #expect(relaunched.tasks.map(\.id) == [post])
    #expect(relaunched.mode(of: post) == .series)
    #expect(relaunched.entries(of: post).map(\.date) == [date("2026-10-19"), date("2026-10-21"), date("2026-10-26")])
    #expect(relaunched.entries(of: post).allSatisfy { $0.isDone == true })
    relaunched.showCompleted = true
    #expect(relaunched.completedTaskIDs.isEmpty)
  }

  @Test("it is one candidate, pulling it into the day plans it, and finishing it takes it off the day")
  func finishingItTakesItOffTheDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .series)

    library.addToPlan(post)
    #expect(library.plan.entries.map(\.task.id) == [post])

    library.complete(post)

    #expect(library.plan.entries.isEmpty)
    #expect(library.plan.candidates.map(\.task.id) == [post])
    #expect(library.plan.candidates.first?.task.estimate == 90)
  }

  @Test("the day's review lists the occurrence done that day")
  func theReviewListsTheOccurrence() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    let post = try library.task("write a blog post")
    library.setMode(post, to: .series)
    library.show(.today)
    library.addToPlan(post)

    library.complete(post)
    #expect(library.entries(of: post).count == 1)
    library.show(.review)

    #expect(library.review.done.map(\.task.id) == [post])
  }

  @Test("Undo takes the occurrence back: no entry, and the task is on its day again")
  func undoTakesTheOccurrenceBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write a blog post !b 90m")
    library.show(.today)
    let post = try library.task("write a blog post")
    library.setMode(post, to: .series)
    library.addToPlan(post)
    library.complete(post)
    #expect(library.entries(of: post).count == 1)

    library.undo()

    #expect(library.entries(of: post).isEmpty)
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

  @Test("it is a series, and stopping the repeat makes it an ordinary task again")
  func aRepeatMakesItASeries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let task = try captureRoutine(in: library)
    #expect(library.mode(of: task) == .series)

    library.stopRepeating(task)

    #expect(library.mode(of: task) == .standalone)
  }

  @Test("finishing it logs an entry and moves the due date a week on, in the same task")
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
    #expect(relaunched.entries(of: task).map(\.date) == [date("2026-10-19")])
  }

  @Test("finishing it late counts the next one from today")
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

  @Test("Skip moves the due date on without an entry, and Stop Repeating ends the series")
  func skipAndStop() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let task = try captureRoutine(in: library)

    library.skip(task)

    #expect(library.tasks.map(\.id) == [task])
    #expect(library.dueDate(of: task)?.date == date("2026-10-26"))
    #expect(library.entries(of: task).isEmpty)

    library.stopRepeating(task)
    library.complete(task)
    #expect(library.tasks.isEmpty)
  }
}
