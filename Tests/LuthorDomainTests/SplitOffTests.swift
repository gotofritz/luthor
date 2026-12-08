import LuthorDomain
import LuthorTestSupport
import Testing

private let steps = [
  captured("a", "write report", lamport: 1), captured("b", "write report", lamport: 2),
  captured("c", "write report", lamport: 3), captured("other", "walk", lamport: 4),
]

@Suite("When a task is split off from another")
struct SplitOffReplayTests {
  @Test("the step knows the task it was split off from")
  func theStepKnowsItsOrigin() {
    let state = LibraryState.replay(steps + [splitOff("b", from: "a", lamport: 5)])

    #expect(state.splitOrigin(of: TaskID("b")) == TaskID("a"))
    #expect(state.splitOrigin(of: TaskID("a")) == nil)
  }

  @Test("a step split off from a step traces back to the first task, and all of them are one group")
  func aChainTracesBackToTheFirst() {
    let state = LibraryState.replay(
      steps + [splitOff("b", from: "a", lamport: 5), splitOff("c", from: "b", lamport: 6)])

    #expect(state.splitRoot(of: TaskID("c")) == TaskID("a"))
    #expect(state.splitRoot(of: TaskID("a")) == TaskID("a"))
    #expect(state.steps(of: TaskID("b")) == [TaskID("a"), TaskID("b"), TaskID("c")])
    #expect(state.steps(of: TaskID("other")) == [TaskID("other")])
  }

  @Test("a step does not share anything else with the task it was split off from")
  func nothingElseIsShared() {
    let state = LibraryState.replay(
      steps + [estimated("a", as: 60, lamport: 5), splitOff("b", from: "a", lamport: 6), completed("a", lamport: 7)]
    )

    #expect(state.context(.default).openTasks.map(\.id).contains(TaskID("b")))
    #expect(state.context(.default).openTasks.map(\.id).contains(TaskID("a")) == false)
  }

  @Test("the same events in any order give the same state")
  func orderDoesNotMatter() {
    let events = steps + [splitOff("b", from: "a", lamport: 5), splitOff("c", from: "b", lamport: 6)]

    #expect(
      LibraryState.replay(events.reversed()).steps(of: TaskID("c"))
        == LibraryState.replay(events).steps(of: TaskID("c")))
  }

  @Test("a link to or from a task that does not exist, or to itself, is ignored")
  func badLinksAreIgnored() {
    let state = LibraryState.replay(
      steps + [
        splitOff("b", from: "ghost", lamport: 5), splitOff("ghost", from: "a", lamport: 6),
        splitOff("a", from: "a", lamport: 7),
      ])

    #expect(state.splitOrigin(of: TaskID("b")) == nil)
    #expect(state.splitOrigin(of: TaskID("a")) == nil)
  }

  @Test("a link that would close a loop is ignored")
  func aLoopIsIgnored() {
    let state = LibraryState.replay(
      steps + [splitOff("b", from: "a", lamport: 5), splitOff("a", from: "b", lamport: 6)])

    #expect(state.splitOrigin(of: TaskID("a")) == nil)
    #expect(state.steps(of: TaskID("a")) == [TaskID("a"), TaskID("b")])
  }

  @Test("deleting a task takes its link with it, and the group goes on without it")
  func deletingATask() {
    let state = LibraryState.replay(
      steps + [
        splitOff("b", from: "a", lamport: 5), splitOff("c", from: "b", lamport: 6), taskDeleted("b", lamport: 7),
      ])

    #expect(state.splitOrigin(of: TaskID("b")) == nil)
    #expect(state.steps(of: TaskID("c")) == [TaskID("c")])
    #expect(state.steps(of: TaskID("a")) == [TaskID("a")])
  }

  @Test("a compaction carries the link over, as an export cannot hold it")
  func isBeyondExport() {
    #expect(splitOff("b", from: "a").payload.isBeyondExport)
  }
}

@Suite("When a split is recorded by a command")
struct SplitOffCommandTests {
  @Test("it writes one TaskSplitOff, and refuses a task that does not exist")
  func writesOneEvent() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.splitOff(taskID: TaskID("b"), from: TaskID("a"), log: steps)

    #expect(events.map(\.payload) == [.taskSplitOff(TaskSplitOff(taskID: TaskID("b"), origin: TaskID("a")))])
    #expect(throws: CommandError.self) { try commands.splitOff(taskID: TaskID("b"), from: TaskID("ghost"), log: steps) }
  }
}
