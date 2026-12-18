import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on. Finishing and skipping an occurrence are in
// SeriesFlowTests.

private let weekly = RepeatRule(every: 1, unit: .week)

/// Captures "water plants" and gives it, on its card, a hard deadline today and a weekly repeat.
@MainActor
private func captureWeeklyRoutine(in library: LibraryViewModel) throws -> TaskID {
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

@MainActor
@Suite("Given a repeating task, when I stop it or give it up")
struct EndRepeatingFlowTests {
  @Test(
    "Stop Repeating keeps the task and its due date, and completing it makes no next one",
    .scenario("repeating-tasks", "Stop Repeating"))
  func stopRepeatingKeepsTheTask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let task = try captureWeeklyRoutine(in: library)

    library.stopRepeating(task)
    #expect(library.repeatRule(of: task) == nil)
    #expect(library.dueDate(of: task)?.date == date("2026-10-19"))
    library.complete(task)

    #expect(library.tasks.isEmpty)
  }

  @Test("Drop Task and Send to Someday end the series")
  func dropAndSomedayEndTheSeries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let dropped = try captureWeeklyRoutine(in: library)
    library.dropTask(dropped)
    #expect(library.tasks.isEmpty)

    let someday = try captureWeeklyRoutine(in: library)
    library.sendToSomeday(someday)
    #expect(library.repeatRule(of: someday) == nil)
    library.complete(someday)

    library.show(.priorities)
    library.togglePriority(.someday)
    #expect(library.tasks.isEmpty)
  }
}

@MainActor
@Suite("Given a task with no due date, when I give it a repeat")
struct RepeatWithoutDueDateFlowTests {
  @Test("it stays without one and repeats after it is done", .scenario("repeating-tasks", "Repeat without a due date"))
  func itStaysWithoutOne() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay rent")
    let task = try library.task("pay rent")
    library.showDay(date("2026-10-21"))

    library.setRepeat(task, to: RepeatRule(every: 1, unit: .month))

    #expect(library.dueDate(of: task) == nil)
    #expect(library.repeatRule(of: task) == RepeatRule(every: 1, unit: .month, afterCompletion: true))
  }
}
