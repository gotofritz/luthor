import LuthorDomain
import LuthorTestSupport
import Testing

@Suite struct CaptureCommandTests {
  @Test func captureOnEmptyLogStartsLamportAtOne() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "buy milk", in: .default, log: [])

    #expect(
      events == [
        EventEnvelope(
          id: EventID("id-1"),
          deviceID: DeviceID("mac"),
          lamport: 1,
          payload: .taskCaptured(TaskCaptured(taskID: TaskID("id-2"), title: "buy milk", contextID: .default))
        )
      ])
  }

  @Test func captureFollowsTheHighestLamportInTheLog() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let log = [captured("t1", "a", lamport: 7), captured("t2", "b", lamport: 3)]

    let events = try commands.capture(title: "c", in: .default, log: log)

    #expect(events.map(\.lamport) == [8])
  }

  @Test(.scenario("task-capture", "Surrounding whitespace is trimmed")) func captureTrimsSurroundingWhitespace() throws
  {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "  buy milk \n", in: .default, log: [])

    #expect(
      events.map(\.payload) == [
        .taskCaptured(TaskCaptured(taskID: TaskID("id-2"), title: "buy milk", contextID: .default))
      ])
  }

  @Test(.scenario("task-capture", "A blank title is refused"), arguments: ["", "   ", "\n\t"])
  func captureRejectsABlankTitle(title: String) {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    #expect(throws: CommandError.blankTitle) {
      try commands.capture(title: title, in: .default, log: [])
    }
  }
}

@Suite("When captured text carries the quick-capture syntax")
struct QuickCaptureCommandTests {
  @Test(.scenario("task-capture", "Each tag writes its own event")) func priorityAndEstimateTagsEachWriteTheirOwnEvent()
    throws
  {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "call bank !a 15m", in: .default, log: [])

    #expect(
      events.map(\.payload) == [
        .taskCaptured(TaskCaptured(taskID: TaskID("id-2"), title: "call bank", contextID: .default)),
        .taskPrioritized(TaskPrioritized(taskID: TaskID("id-2"), priority: .critical)),
        .taskEstimated(TaskEstimated(taskID: TaskID("id-2"), minutes: 15)),
      ])
    #expect(events.map(\.lamport) == [1, 2, 3])
  }

  @Test func onlyAnEstimateTagWritesOneExtraEvent() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "call bank 15m", in: .default, log: [])

    #expect(
      events.map(\.payload) == [
        .taskCaptured(TaskCaptured(taskID: TaskID("id-2"), title: "call bank", contextID: .default)),
        .taskEstimated(TaskEstimated(taskID: TaskID("id-2"), minutes: 15)),
      ])
  }

  @Test(.scenario("task-capture", "Plain text writes one event")) func plainTextWritesOnlyTaskCaptured() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.capture(title: "buy milk", in: .default, log: [])

    #expect(
      events.map(\.payload) == [
        .taskCaptured(TaskCaptured(taskID: TaskID("id-2"), title: "buy milk", contextID: .default))
      ])
  }

  @Test(.scenario("task-capture", "Only tags is a blank title")) func textThatIsOnlyTagsIsABlankTitle() {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    #expect(throws: CommandError.blankTitle) {
      try commands.capture(title: "!a 15m", in: .default, log: [])
    }
  }

  @Test(.scenario("task-capture", "Captured into a project")) func captureIntoAProjectAlsoParsesTheSyntax() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())
    let created = try commands.createProject(title: "Home", kind: .parallel, in: .default, log: [])

    let events = try commands.capture(title: "call bank !b", into: TaskID("id-2"), log: created)

    #expect(
      events.map(\.payload) == [
        .taskCaptured(
          TaskCaptured(taskID: TaskID("id-4"), title: "call bank", contextID: .default, parentID: TaskID("id-2"))),
        .taskPrioritized(TaskPrioritized(taskID: TaskID("id-4"), priority: .important)),
      ])
  }
}

@Suite struct CompleteCommandTests {
  static let log = [
    captured("abc123", "buy milk", lamport: 1),
    captured("abd456", "call mum", lamport: 2),
    captured("ffe789", "pay rent", lamport: 3),
    completed("ffe789", lamport: 4),
  ]

  @Test func completeByTaskIDCompletesExactlyThatTask() throws {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    let events = try commands.complete(taskID: TaskID("abd456"), log: Self.log)

    #expect(events == [completed("abd456", id: "id-1", lamport: 5)])
  }

  @Test(arguments: ["ffe789", "abc", "nope"])
  func completeByTaskIDRejectsATaskThatIsNotOpen(taskID: String) {
    let commands = Commands(deviceID: DeviceID("mac"), ids: SequentialIDs())

    #expect(throws: CommandError.noOpenTask(taskID)) {
      try commands.complete(taskID: TaskID(taskID), log: Self.log)
    }
  }
}
