import LuthorDomain
import LuthorTestSupport
import Testing

private let monday = date("2026-10-19")
private let wednesday = date("2026-10-21")

@Suite("When a task has entries dated days")
struct TaskOnDayTests {
  @Test(
    "it is on each day an unticked entry says, and in the plan of each",
    .scenario("day-planning", "On several days"))
  func onSeveralDays() {
    let state = LibraryState.replay([
      captured("t1", "write report", lamport: 1),
      entrySet("n1", task: "t1", "outline", on: "2026-10-19", lamport: 2),
      entrySet("n2", task: "t1", "draft", on: "2026-10-21", lamport: 3),
    ])

    #expect(state.plannedDays(of: TaskID("t1")) == [monday, wednesday])
    #expect(state.plan(for: .default, on: monday, today: monday).entries.map(\.task.id) == [TaskID("t1")])
    #expect(state.plan(for: .default, on: wednesday, today: monday).entries.map(\.task.id) == [TaskID("t1")])
  }

  @Test(
    "ticking the entry takes the task off its day",
    .scenario("day-planning", "A ticked entry does not"))
  func aTickedEntryDoesNotPutItOnADay() {
    let state = LibraryState.replay([
      captured("t1", "write report", lamport: 1),
      entrySet("n1", task: "t1", "outline", on: "2026-10-19", lamport: 2),
      entrySet("n1", task: "t1", "outline", done: true, on: "2026-10-19", lamport: 3),
    ])

    #expect(state.plannedDays(of: TaskID("t1")).isEmpty)
    #expect(state.isOn(TaskID("t1"), day: monday) == false)
  }

  @Test(
    "changing the date of an entry moves the task to the new day",
    .scenario("day-planning", "The entry plans the task"))
  func changingTheDateMovesTheTask() {
    let state = LibraryState.replay([
      captured("t1", "write report", lamport: 1),
      entrySet("n1", task: "t1", "outline", on: "2026-10-19", lamport: 2),
      entrySet("n1", task: "t1", "outline", on: "2026-10-21", lamport: 3),
    ])

    #expect(state.plannedDays(of: TaskID("t1")) == [wednesday])
  }
}
