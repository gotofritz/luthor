import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on.

@MainActor
@Suite("Given tasks of the same priority, when one has a hard deadline")
struct HardDeadlineFlowTests {
  @Test("it comes first among Today's candidates once the deadline is due, and stays so after a relaunch")
  func itComesFirstOnceTheDeadlineIsDue() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("pay tax")
    library.capture("write report")
    let tax = try library.task("pay tax")
    let report = try library.task("write report")
    library.prioritize(tax, as: .important)
    library.prioritize(report, as: .important)
    library.show(.today)
    #expect(library.plan.candidates.map(\.task.title) == ["pay tax", "write report"])

    library.setDue(report, to: date("2026-10-19"), isHard: true)

    #expect(library.plan.candidates.map(\.task.title) == ["write report", "pay tax"])
    #expect(library.plan.candidates.map(\.reason) == ["B priority, due 2026-10-19", "B priority"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    #expect(relaunched.plan.candidates.map(\.task.title) == ["write report", "pay tax"])
  }

  @Test("a deadline months ahead leaves the order alone, and the nearer it comes the higher the task ranks")
  func aDeadlineMonthsAheadLeavesTheOrderAlone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay tax")
    library.capture("write report")
    let tax = try library.task("pay tax")
    let report = try library.task("write report")
    library.prioritize(tax, as: .important)
    library.prioritize(report, as: .important)
    library.setDue(report, to: date("2027-04-21"), isHard: true)
    library.show(.today)
    #expect(library.plan.candidates.map(\.task.title) == ["pay tax", "write report"])

    library.showDay(date("2027-04-14"))

    #expect(library.plan.candidates.map(\.task.title) == ["write report", "pay tax"])
  }

  @Test("a due date alone never plans the task")
  func aDueDateAloneNeverPlansTheTask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay tax")
    let tax = try library.task("pay tax")

    library.setDue(tax, to: date("2026-10-19"), isHard: true)
    library.show(.today)

    #expect(library.plan.entries.isEmpty)
    #expect(library.plan.candidates.map(\.task.title) == ["pay tax"])
  }

  @Test("a target date ranks the task like a deadline")
  func aTargetDateRanksTheTask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay tax")
    library.capture("write report")
    let tax = try library.task("pay tax")
    let report = try library.task("write report")
    library.prioritize(tax, as: .important)
    library.prioritize(report, as: .important)

    library.setDue(report, to: date("2026-10-19"), isHard: false)
    library.show(.today)

    #expect(library.plan.candidates.map(\.task.title) == ["write report", "pay tax"])
  }
}

@MainActor
@Suite("Given a task card, when I give the task a due date")
struct DueDateCardFlowTests {
  @Test("OK keeps it, and a relaunch still has it; clearing it takes it away")
  func okKeepsItAndClearingTakesItAway() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("pay tax")
    let tax = try library.task("pay tax")
    library.selection = tax
    #expect(library.dueDate(of: tax) == nil)

    library.editCard(.task(tax))
    let due = DueDate(date: date("2026-10-30"), isHard: true)
    library.saveCard(ofTask: tax, TaskCardDraft(title: "pay tax", priority: nil, estimate: nil, due: due, notes: ""))

    let relaunched = launchApp(on: url)
    let again = try relaunched.task("pay tax")
    #expect(relaunched.dueDate(of: again) == due)

    relaunched.editCard(.task(again))
    relaunched.saveCard(
      ofTask: again, TaskCardDraft(title: "pay tax", priority: nil, estimate: nil, due: nil, notes: ""))
    #expect(relaunched.dueDate(of: again) == nil)
  }

  @Test("Cancel keeps nothing")
  func cancelKeepsNothing() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay tax")
    let tax = try library.task("pay tax")
    library.selection = tax

    library.editCard(.task(tax))
    library.cancelCardEdit()

    #expect(library.dueDate(of: tax) == nil)
    #expect(library.editingCard == nil)
  }
}

@MainActor
@Suite("Given a task held back until a start date")
struct StartDateFlowTests {
  @Test(
    "it is no candidate before that day, is one from it, and stays so after a relaunch",
    .scenario("due-and-start-dates", "Not before its day"))
  func itIsNoCandidateBeforeThatDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("pay tax")
    library.capture("write report")
    let tax = try library.task("pay tax")
    library.prioritize(tax, as: .important)
    library.prioritize(try library.task("write report"), as: .important)

    library.setDeferUntil(tax, to: date("2026-10-21"))
    library.show(.today)

    #expect(library.plan.candidates.map(\.task.title) == ["write report"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    #expect(relaunched.plan.candidates.map(\.task.title) == ["write report"])
    relaunched.showDay(date("2026-10-21"))
    #expect(relaunched.plan.candidates.map(\.task.title) == ["pay tax", "write report"])
  }

  @Test(
    "clearing the start date brings it back at once, and undo holds it back again",
    .scenario("due-and-start-dates", "Cleared"))
  func clearingTheStartDateBringsItBack() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("pay tax")
    let tax = try library.task("pay tax")
    library.prioritize(tax, as: .important)
    library.setDeferUntil(tax, to: date("2026-10-21"))
    library.show(.today)
    #expect(library.plan.candidates.isEmpty)

    library.clearDeferUntil(tax)
    #expect(library.plan.candidates.map(\.task.title) == ["pay tax"])

    library.undo()
    #expect(library.plan.candidates.isEmpty)
  }
}

@MainActor
@Suite("Given an appointment, when its card gets times")
struct CardTimesFlowTests {
  @Test(
    "it is due at 14:30 and planned for 10:00 on Wednesday, and both survive a relaunch",
    .scenario("due-and-start-dates", "Surviving a relaunch"))
  func theTimesSurviveARelaunch() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("dentist")
    let dentist = try library.task("dentist")
    library.setDue(dentist, to: date("2026-10-21"), isHard: true)
    library.schedule(dentist, on: date("2026-10-21"))

    library.setDueTime(dentist, to: 14 * 60 + 30)
    library.setPlannedStart(dentist, to: 10 * 60)

    let relaunched = launchApp(on: url)
    #expect(relaunched.dueDate(of: dentist) == DueDate(date: date("2026-10-21"), isHard: true, minute: 870))
    #expect(relaunched.plannedStart(of: dentist) == 600)
  }

  @Test("moving the due date keeps its time, and clearing the date takes the time with it")
  func movingTheDueDateKeepsItsTime() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("dentist")
    let dentist = try library.task("dentist")
    library.setDue(dentist, to: date("2026-10-21"), isHard: true)
    library.setDueTime(dentist, to: 870)

    library.setDue(dentist, to: date("2026-10-22"), isHard: true)
    #expect(library.dueDate(of: dentist) == DueDate(date: date("2026-10-22"), isHard: true, minute: 870))

    library.setDue(dentist, to: nil, isHard: false)
    library.setDue(dentist, to: date("2026-10-23"), isHard: true)
    #expect(library.dueDate(of: dentist) == DueDate(date: date("2026-10-23"), isHard: true))
  }
}
