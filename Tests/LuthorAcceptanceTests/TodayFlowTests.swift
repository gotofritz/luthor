import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// Monday 2026-10-19 is the day the window is launched on: 480 minutes of capacity, a 40% buffer.

@MainActor
@Suite("Given clarified tasks, when the morning plan is made")
struct MorningPlanFlowTests {
  @Test("pulling tasks in fills the plan in priority order, with the buffer always in sight")
  func pullingTasksInFillsThePlanWithTheBufferInSight() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("tidy desk !c")
    library.capture("write report !a 120m")
    library.capture("call bank !b 30m")
    library.show(.today)

    #expect(library.plan.candidates.map(\.task.title) == ["write report", "call bank", "tidy desk"])
    try library.addToPlan(library.task("tidy desk"))
    try library.addToPlan(library.task("call bank"))
    try library.addToPlan(library.task("write report"))

    #expect(library.plan.entries.map(\.task.title) == ["write report", "call bank", "tidy desk"])
    #expect(library.plan.candidates.isEmpty)
    #expect(library.plan.entries.map(\.isUnestimated) == [false, false, true])
  }
}

@MainActor
@Suite("Given a plan with an order of my own")
struct ManualOrderFlowTests {
  @Test(
    "the order I chose wins over the suggested one and is kept after a relaunch",
    .scenario("day-planning", "My order wins"))
  func theOrderIChoseWinsAndIsKept() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 60m")
    library.capture("call bank !b 30m")
    library.capture("tidy desk !a 15m")
    library.show(.today)
    try library.addToPlan(library.task("write report"))
    try library.addToPlan(library.task("call bank"))
    #expect(library.plan.entries.map(\.task.title) == ["write report", "call bank"])

    try library.moveInPlan(library.task("call bank"), by: -1)
    try library.addToPlan(library.task("tidy desk"))

    // The new task follows the order I chose, although the suggestion would put its A first.
    #expect(library.plan.entries.map(\.task.title) == ["call bank", "write report", "tidy desk"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    #expect(relaunched.plan.entries.map(\.task.title) == ["call bank", "write report", "tidy desk"])
  }

  @Test("each suggested place is explained")
  func eachSuggestedPlaceIsExplained() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)

    try library.addToPlan(library.task("write report"))

    #expect(library.plan.entries.map(\.reason) == ["A priority"])
  }
}

@MainActor
@Suite("Given a task in the plan")
struct DecideFromThePlanFlowTests {
  @Test(
    "deferring it moves the same task to the next day and duplicates nothing", .scenario("day-planning", "Deferred"))
  func deferringMovesTheSameTaskToTheNextDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report !a 60m")
    library.show(.today)
    let report = try library.task("write report")
    library.addToPlan(report)

    library.deferToTomorrow(report)

    #expect(library.plan.entries.isEmpty)
    library.showNextDay()
    #expect(library.plan.entries.map(\.task.id) == [report])
    #expect(library.planSlots.map(\.start) == [540])
    library.changeGlobalDayStart(8 * 60 + 30)
    #expect(library.planSlots.map(\.start) == [510])
  }

  @Test("sending it to someday takes it out of the plan and of the candidates")
  func sendingItToSomedayTakesItOutOfThePlan() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("learn piano !a 30m")
    library.show(.today)
    let piano = try library.task("learn piano")
    library.addToPlan(piano)

    library.sendToSomeday(piano)

    #expect(library.plan.entries.isEmpty)
    #expect(library.plan.candidates.isEmpty)
    library.show(.priorities)
    library.togglePriority(.someday)
    #expect(library.tasks.map(\.id) == [piano])
  }

  @Test("dropping it removes the task from every list")
  func droppingItRemovesTheTaskFromEveryList() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("old idea !b 30m")
    library.show(.today)
    let idea = try library.task("old idea")
    library.addToPlan(idea)

    library.dropTask(idea)

    #expect(library.plan.entries.isEmpty)
    #expect(library.plan.candidates.isEmpty)
    library.show(.priorities)
    for priority in Priority.allCases { library.togglePriority(priority) }
    #expect(library.tasks.isEmpty)
  }
}

@MainActor
@Suite("Given a task delegated with a follow-up date")
struct DelegationFlowTests {
  @Test(
    "it leaves the plan and its totals, waits in Waiting for, and returns on the follow-up date",
    .scenario("day-planning", "Back on the follow-up date"))
  func itLeavesThePlanWaitsAndReturnsOnTheFollowUpDate() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("get quote !b 30m")
    library.capture("write report !a 60m")
    library.show(.today)
    let quote = try library.task("get quote")
    try library.addToPlan(library.task("write report"))
    library.addToPlan(quote)

    library.delegate(quote, to: "Sam", followUp: date("2026-10-21"))

    #expect(library.plan.entries.map(\.task.title) == ["write report"])
    #expect(library.plan.candidates.isEmpty)
    #expect(library.waiting.map(\.delegation.person) == ["Sam"])
    #expect(library.waiting.map(\.delegation.since) == [date("2026-10-19")])
    #expect(library.waiting.map(\.isFollowUpDue) == [false])

    let onFollowUpDay = launchApp(on: url, today: date("2026-10-21"))
    onFollowUpDay.show(.today)
    // "write report", still open, waits among the leftovers of Monday; "get quote" is back as a candidate.
    #expect(onFollowUpDay.carryOver.map(\.entry.task.title) == ["write report"])
    #expect(onFollowUpDay.plan.candidates.map(\.task.title) == ["get quote"])
    #expect(onFollowUpDay.waiting.map(\.isFollowUpDue) == [true])
  }

  @Test(
    "reclaiming it makes it a candidate again, and nothing was completed or dropped",
    .scenario("day-planning", "Reclaimed"))
  func reclaimingItMakesItACandidateAgain() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("get quote !b 30m")
    library.show(.today)
    let quote = try library.task("get quote")
    library.delegate(quote, to: "Sam", followUp: nil)
    #expect(library.plan.candidates.isEmpty)

    library.reclaim(quote)

    #expect(library.waiting.isEmpty)
    #expect(library.plan.candidates.map(\.task.id) == [quote])
  }
}

@MainActor
@Suite("Given a task waited for from the inbox")
struct WaitFromAnyViewFlowTests {
  @Test("it becomes multiple with an entry, and stopping the wait adds another, after a relaunch")
  func waitingFromTheInboxLeavesEntries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"), today: date("2026-10-19"))
    library.capture("get quote")
    library.show(.inbox)
    let quote = try library.task("get quote")

    library.delegate(quote, to: "Sam", followUp: nil)
    #expect(library.isWaiting(quote))
    library.reclaim(quote)

    let relaunched = launchApp(on: dir.file("events.jsonl"), today: date("2026-10-19"))
    relaunched.show(.inbox)
    #expect(relaunched.mode(of: quote) == .multiple)
    #expect(relaunched.entries(of: quote).map(\.text) == ["waiting for Sam", "stopped waiting for Sam"])
    #expect(relaunched.entries(of: quote).map(\.isDone) == [true, true])
    #expect(relaunched.tasks.first?.notes == nil)
    #expect(!relaunched.isWaiting(quote))
  }
}

@MainActor
@Suite("Given two contexts")
struct PlanPerContextFlowTests {
  @Test("the work day and the private evening are planned apart")
  func theWorkDayAndThePrivateEveningArePlannedApart() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    let work = try library.createContext("Work")
    library.capture("write report !a 60m")
    library.show(.today)
    try library.addToPlan(library.task("write report"))

    library.showContext(.default)
    library.show(.today)

    #expect(library.plan.entries.isEmpty)
    #expect(library.plan.candidates.isEmpty)
    library.showContext(work)
    library.show(.today)
    #expect(library.plan.entries.map(\.task.title) == ["write report"])
  }
}

@MainActor
@Suite("Given a task on the calendar with lunch after it")
struct EditTimesFlowTests {
  @Test("stretching it to the next task and splitting it in the same window keeps both parts after a relaunch")
  func stretchingAndSplittingInOneWindow() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report !a 60m")
    library.show(.today)
    library.showNextDay()  // a day that is not today, so the clock does not choose the times
    let report = try library.task("write report")
    library.addToPlan(report)
    library.addBlock(title: "Lunch", start: 720, end: 780)
    var form = try #require(library.timesForm(ofTask: report))
    let next = try #require(library.neighbours(ofTask: report).nextStart)
    form.setKeepsDuration(false)

    form.set(.aEnd, to: next)
    form.setSplits(true)
    library.applyTimes(form, toTask: report)

    let slots = library.planSlots.sorted { $0.start < $1.start }
    #expect(slots.map(\.start) == [540, 631])
    #expect(slots.map(\.end) == [630, 720])
    #expect(slots.map(\.entry.task.title) == ["write report", "write report"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.planSlots.sorted { $0.start < $1.start }.map(\.start) == [540, 631])
    #expect(relaunched.planBlocks.map(\.start) == [720])
  }
}

@MainActor
@Suite("Given the calendar showing tomorrow")
struct AddTaskOnTheCalendarFlowTests {
  @Test("the plus button adds a task to that day, which is still there after a relaunch")
  func thePlusButtonAddsATaskToThatDay() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.show(.today)
    library.showNextDay()

    library.addTaskOnShownDay()
    library.setNewItemTitle("book dentist")
    let card = try #require(library.newItem?.card)
    library.saveNewItem(card)

    #expect(library.plan.entries.map(\.task.title) == ["book dentist"])
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    #expect(relaunched.plan.entries.map(\.task.title) == ["book dentist"])
  }

  @Test("in the Calendar view the plus button adds a task to the day picked")
  func thePlusButtonOfTheCalendarAddsATask() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.show(.calendar)
    library.showCalendarDay(library.today.adding(days: 2))

    library.addTaskOnCalendarDay()
    library.setNewItemTitle("renew passport")
    let card = try #require(library.newItem?.card)
    library.saveNewItem(card)

    #expect(library.calendarEntries.map(\.task.title) == ["renew passport"])
  }
}

@MainActor
@Suite("Given an empty day in the calendar")
struct DrawTaskOnTheGridFlowTests {
  @Test("drawing a span on the hour grid adds a task at that time, which is still there after a relaunch")
  func drawingASpanAddsATaskAtThatTime() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.show(.today)
    library.showNextDay()

    #expect(library.addTaskDrawn(between: 870, and: 810))
    library.setNewItemTitle("call bank")
    let card = try #require(library.newItem?.card)
    library.saveNewItem(card)

    let slot = try #require(library.planSlots.first)
    #expect(slot.entry.task.title == "call bank")
    #expect(slot.start == 810)
    #expect(slot.end == 870)
    #expect(library.addTaskDrawn(between: 840, and: 900) == false)
    let relaunched = launchApp(on: url)
    relaunched.show(.today)
    relaunched.showNextDay()
    let kept = try #require(relaunched.planSlots.first)
    #expect(kept.start == 810)
    #expect(kept.end == 870)
  }
}
