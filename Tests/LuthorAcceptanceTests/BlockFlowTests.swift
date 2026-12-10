import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A block is a stretch of a day that points at a task, or at none. These flows run on tomorrow, a day that is not
// today, so the clock does not choose any time.

@MainActor
@Suite("Given a planned task of two hours on a day")
struct TwoBlocksOfOneTaskFlowTests {
  @Test("two blocks of the task stand on the calendar, each with its own times, and survive a relaunch")
  func twoBlocksSurviveARelaunch() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)

    library.addBlock(forTask: report, start: 540, end: 600)
    library.addBlock(forTask: report, start: 780, end: 870)

    #expect(library.plan.entries.map(\.task.id) == [report])
    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.entry.task.id) == [report, report])
    #expect(slots.map(\.start) == [540, 780])
    #expect(slots.map(\.end) == [600, 870])
    #expect(Set(slots.compactMap(\.blockID)).count == 2)
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    let kept = relaunched.planSlots.sorted { $0.start < $1.start }
    #expect(kept.map(\.start) == [540, 780])
    #expect(kept.map(\.end) == [600, 870])
    #expect(relaunched.plan.entries.map(\.task.id) == [report])
  }

  @Test("moving one block leaves the other block and the estimate alone")
  func movingOneBlockLeavesTheOtherAlone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 540, end: 600)
    library.addBlock(forTask: report, start: 780, end: 870)
    let second = try #require(library.planSlots.first { $0.start == 780 }?.blockID)

    library.moveBlock(second, toStart: 900)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.start) == [540, 900])
    #expect(slots.map(\.end) == [600, 990])
    #expect(library.tasks.first { $0.id == report }?.estimate == 120)
  }

  @Test("removing one block leaves the other, and removing both lets the task follow the plan again")
  func removingBlocks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 780, end: 870)
    library.addBlock(forTask: report, start: 540, end: 600)
    let first = try #require(library.planSlots.first { $0.start == 540 }?.blockID)
    let second = try #require(library.planSlots.first { $0.start == 780 }?.blockID)

    library.removeBlock(first)
    #expect(library.planSlots.map(\.start) == [780])
    library.removeBlock(second)

    #expect(library.plan.entries.map(\.task.id) == [report])
    #expect(library.planSlots.map(\.start) == [library.plan.dayStart])
    #expect(library.planSlots.map(\.end) == [library.plan.dayStart + 120])
    #expect(library.planSlots.compactMap(\.blockID).isEmpty)
  }

  @Test("undo takes back a block and redo puts it back")
  func undoTakesBackABlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 780, end: 870)

    library.undo()
    #expect(library.planSlots.compactMap(\.blockID).isEmpty)
    library.redo()

    #expect(library.planSlots.map(\.start) == [780])
    #expect(library.planSlots.map(\.end) == [870])
  }
}

@MainActor
@Suite("Given a block with no task on the calendar")
struct UntrackedBlockFlowTests {
  @Test("it is an untracked block that tasks go round, kept after a relaunch")
  func anUntrackedBlockIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 540, end: 600)

    library.addBlock(title: "Lunch", start: 570, end: 630)

    let lunch = try #require(library.planBlocks.first)
    #expect(lunch.title == "Lunch")
    #expect(lunch.taskID == nil)
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.planBlocks.map(\.title) == ["Lunch"])
    #expect(relaunched.planBlocks.map(\.start) == [570])
  }
}

@MainActor
@Suite("Given a block ticked as done")
struct TickedBlockFlowTests {
  @Test("it keeps its place when another block is put on it, and unticking lets it move again")
  func aTickedBlockKeepsItsPlace() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 60m")
    library.capture("call bank !b 30m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    let bank = try library.task("call bank")
    library.addToPlan(report)
    library.addToPlan(bank)
    library.addBlock(forTask: report, start: 540, end: 600)
    library.addBlock(forTask: bank, start: 660, end: 690)
    let reportBlock = try #require(library.planSlots.first { $0.entry.task.id == report }?.blockID)
    let bankBlock = try #require(library.planSlots.first { $0.entry.task.id == bank }?.blockID)

    library.tickBlock(reportBlock)

    #expect(library.planDone.map(\.blockID) == [reportBlock])
    #expect(library.planSlots.map(\.blockID) == [bankBlock])
    library.moveBlock(bankBlock, toStart: 560)
    #expect(library.planSlots.map(\.start) == [600])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.planDone.map(\.blockID) == [reportBlock])
    relaunched.untickBlock(reportBlock)
    #expect(relaunched.planDone.isEmpty)
    #expect(relaunched.planSlots.map(\.blockID).count == 2)
  }
}

@MainActor
@Suite("Given a task on the calendar")
struct EditTimesOfABlockFlowTests {
  @Test("Edit Times changes the times of that block and not the task's estimate")
  func editTimesChangesTheBlockOnly() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 780, end: 840)
    let block = try #require(library.planSlots.first?.blockID)
    var form = try #require(library.timesForm(ofBlock: block))
    form.setKeepsDuration(false)

    form.set(.aEnd, to: 900)
    library.applyTimes(form, toBlock: block)

    let slot = try #require(library.planSlots.first)
    #expect(slot.start == 780)
    #expect(slot.end == 900)
    #expect(library.tasks.first { $0.id == report }?.estimate == 60)
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.planSlots.first?.end == 900)
  }

  @Test("giving the task a start time makes it a block as long as its estimate, which stays after the estimate changes")
  func aStartTimeMakesABlockOfTheEstimateLength() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)

    library.place(report, atMinute: 600)
    library.estimate(report, as: 90)

    let slot = try #require(library.planSlots.first)
    #expect(slot.blockID != nil)
    #expect(slot.start == 600)
    #expect(slot.end == 660)
  }
}

@MainActor
@Suite("Given a task planned for tomorrow")
struct BlocksOnSeveralDaysFlowTests {
  @Test("a block on another day puts the task on that day as well, and both days are kept after a relaunch")
  func blocksOnTwoDays() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 540, end: 600)
    library.showNextDay()

    library.addBlock(forTask: report, start: 780, end: 840)

    #expect(library.plan.entries.map(\.task.id) == [report])
    #expect(library.planSlots.map(\.start) == [780])
    library.showPreviousDay()
    #expect(library.planSlots.map(\.start) == [540])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    relaunched.showNextDay()
    #expect(relaunched.planSlots.map(\.start) == [780])
    #expect(relaunched.planSlots.map(\.end) == [840])
  }

  @Test("taking it off one day leaves its blocks on the other")
  func takingItOffOneDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 120m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 540, end: 600)
    library.showNextDay()
    library.addBlock(forTask: report, start: 780, end: 840)

    library.removeFromPlan(report)

    #expect(library.plan.entries.isEmpty)
    library.showPreviousDay()
    #expect(library.planSlots.map(\.start) == [540])
  }
}

@MainActor
@Suite("Given a task with a block and lunch after it")
struct AddAnotherBlockFlowTests {
  @Test("Add Another Block puts a block as long as the estimate in the first gap, round the others")
  func addAnotherBlockFindsTheFirstGap() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: library.plan.dayStart, end: library.plan.dayStart + 30)
    library.addBlock(title: "Lunch", start: library.plan.dayStart + 30, end: library.plan.dayStart + 90)

    library.addAnotherBlock(of: report)

    let starts = library.planSlots.map(\.start).sorted()
    #expect(starts == [library.plan.dayStart, library.plan.dayStart + 90])
    #expect(library.planSlots.map(\.end).max() == library.plan.dayStart + 150)
  }

  @Test("it starts from the end of the task's latest block, not from the day start")
  func addAnotherBlockFollowsTheLatestBlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 14 * 60, end: 15 * 60)

    library.addAnotherBlock(of: report)

    #expect(library.planSlots.map(\.start).sorted() == [14 * 60, 15 * 60])
    #expect(library.planSlots.map(\.end).max() == 16 * 60)
  }
}

@MainActor
@Suite("Given a task with two blocks on a day")
struct RenamedBlockTaskFlowTests {
  @Test("renaming the task gives both blocks the new title")
  func renamingTheTaskRetitlesBothBlocks() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)
    #expect(library.planSlots.map(\.entry.task.title) == ["draft report", "draft report"])

    library.rename(report, to: "draft report 2")

    #expect(library.planSlots.map(\.entry.task.title) == ["draft report 2", "draft report 2"])
  }

  @Test("the card's planned time is the start of the first block that is not done")
  func plannedTimeIsTheFirstOpenBlock() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)
    let first = try #require(library.planSlots.first { $0.start == 545 }?.blockID)

    library.tickBlock(first)

    #expect(library.plannedStart(of: report) == 605)
  }

  @Test("changing the task's estimate leaves the length of each block alone")
  func changingTheEstimateLeavesBlocksAlone() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.addToPlan(report)
    library.addBlock(forTask: report, start: 545, end: 605)
    library.addAnotherBlock(of: report)

    library.estimate(report, as: 120)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map { $0.end - $0.start } == [60, 60])
  }

  @Test("with a start set from the card, an estimate change leaves both blocks alone")
  func estimateChangeAfterCardStart() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("draft report !a 60m")
    library.show(.today)
    library.showNextDay()
    let report = try library.task("draft report")
    library.addToPlan(report)
    library.setPlannedStart(report, to: 545)
    library.addAnotherBlock(of: report)
    #expect(library.planSlots.count == 2)

    library.estimate(report, as: 120)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map { $0.end - $0.start } == [60, 60])
  }
}
