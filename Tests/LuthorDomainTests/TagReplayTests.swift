import LuthorDomain
import LuthorTestSupport
import Testing

private let work = [
  contextCreated("work", "Work", lamport: 0),
  captured("t1", "call bank", lamport: 1),
  captured("t2", "write report", context: "work", lamport: 1),
  tagCreated("calls", "calls", lamport: 1),
  tagCreated("deep", "deep-work", context: "work", lamport: 1),
]

@Suite("When tags are replayed")
struct TagReplayTests {
  @Test("a tag belongs to the context it was created in, in creation order", .scenario("tags", "In its context"))
  func aTagBelongsToItsContext() {
    let state = LibraryState.replay(work + [tagCreated("home", "home", lamport: 2)])

    #expect(
      state.tags(in: .default) == [
        TagItem(id: TagID("calls"), name: "calls", contextID: .default),
        TagItem(id: TagID("home"), name: "home", contextID: .default),
      ])
    #expect(
      state.tags(in: ContextID("work")) == [TagItem(id: TagID("deep"), name: "deep-work", contextID: ContextID("work"))]
    )
  }

  @Test("the same name in two contexts is two different tags", .scenario("tags", "The same name twice"))
  func theSameNameInTwoContextsIsTwoTags() {
    let state = LibraryState.replay(work + [tagCreated("calls-work", "calls", context: "work", lamport: 2)])

    #expect(state.tags(in: .default).map(\.id) == [TagID("calls")])
    #expect(state.tags(in: ContextID("work")).map(\.id) == [TagID("deep"), TagID("calls-work")])
  }

  @Test("a tag created twice stays one tag", .scenario("tags", "Created twice"))
  func aTagCreatedTwiceStaysOne() {
    let state = LibraryState.replay(work + [tagCreated("calls", "calls again", id: "again", lamport: 2)])

    #expect(state.tags(in: .default).map(\.name) == ["calls"])
  }

  @Test("a tag in a context that does not exist is ignored")
  func aTagInAnUnknownContextIsIgnored() {
    let state = LibraryState.replay(work + [tagCreated("ghost", "ghost", context: "nowhere", lamport: 2)])

    #expect(state.tags(in: ContextID("nowhere")).isEmpty)
  }

  @Test("a tagged task lists the tag, and the tag lists the task", .scenario("tags", "Tagged"))
  func aTaggedTaskListsTheTag() {
    let state = LibraryState.replay(work + [tagged("t1", with: "calls")])

    #expect(state.tags(of: TaskID("t1")).map(\.name) == ["calls"])
    #expect(state.tasks(tagged: TagID("calls")) == [item("t1", "call bank")])
  }

  @Test("tagging twice is the same as tagging once", .scenario("tags", "Tagged twice"))
  func taggingTwiceIsTheSameAsOnce() {
    let events = work + [tagged("t1", with: "calls"), tagged("t1", with: "calls", id: "again", lamport: 3)]
    let state = LibraryState.replay(events)

    #expect(state.tags(of: TaskID("t1")).count == 1)
  }

  @Test("a task has its tags in the order they were created")
  func aTaskHasItsTagsInCreationOrder() {
    let events =
      work + [
        tagCreated("home", "home", lamport: 2), tagged("t1", with: "home", lamport: 3),
        tagged("t1", with: "calls", lamport: 4),
      ]

    #expect(LibraryState.replay(events).tags(of: TaskID("t1")).map(\.name) == ["calls", "home"])
  }

  @Test("untagging takes the tag off and leaves the others", .scenario("tags", "Untagged"))
  func untaggingTakesTheTagOff() {
    let events =
      work + [
        tagCreated("home", "home", lamport: 2), tagged("t1", with: "calls", lamport: 3),
        tagged("t1", with: "home", lamport: 4), untagged("t1", from: "calls", lamport: 5),
      ]
    let state = LibraryState.replay(events)

    #expect(state.tags(of: TaskID("t1")).map(\.name) == ["home"])
    #expect(state.tasks(tagged: TagID("calls")).isEmpty)
  }

  @Test("a tagged and untagged task is the same state as one never tagged")
  func aTaggedAndUntaggedTaskIsAsIfNeverTagged() {
    let state = LibraryState.replay(work + [tagged("t1", with: "calls"), untagged("t1", from: "calls")])

    #expect(state == LibraryState.replay(work))
  }

  @Test("a tag of another context cannot be put on a task")
  func aTagOfAnotherContextCannotBePutOnATask() {
    let state = LibraryState.replay(work + [tagged("t1", with: "deep")])

    #expect(state.tags(of: TaskID("t1")).isEmpty)
  }

  @Test("a tag that does not exist and a dropped task are ignored")
  func anUnknownTagAndADroppedTaskAreIgnored() {
    let state = LibraryState.replay(
      work + [tagged("t1", with: "ghost"), dropped("t1", lamport: 2), tagged("t1", with: "calls", lamport: 3)])

    #expect(state.tags(of: TaskID("t1")).isEmpty)
  }

  @Test("tags survive completing a task and reopening it", .scenario("tags", "Completed and reopened"))
  func tagsSurviveCompletionAndReopening() {
    let events = work + [tagged("t1", with: "calls"), completed("t1", lamport: 3), reopened("t1", lamport: 4)]

    #expect(LibraryState.replay(events).tasks(tagged: TagID("calls")) == [item("t1", "call bank")])
  }

  @Test("a completed task is not listed under its tag", .scenario("tags", "Completed tasks are not listed"))
  func aCompletedTaskIsNotListed() {
    let state = LibraryState.replay(work + [tagged("t1", with: "calls"), completed("t1", lamport: 3)])

    #expect(state.tasks(tagged: TagID("calls")).isEmpty)
  }

  @Test("taking a task to another context takes its tags off", .scenario("tags", "To another context"))
  func takingATaskToAnotherContextTakesItsTagsOff() {
    let events = work + [tagged("t1", with: "calls"), movedToContext("t1", toContext: "work", lamport: 3)]
    let state = LibraryState.replay(events)

    #expect(state.tags(of: TaskID("t1")).isEmpty)
    #expect(state.tasks(tagged: TagID("calls")).isEmpty)
  }

  @Test("taking a project to another context takes the tags off its tasks")
  func takingAProjectToAnotherContextTakesTheTagsOffItsTasks() {
    let events =
      work + [
        projectCreated("p1", "taxes", lamport: 1), moved("t1", to: "p1", lamport: 2),
        tagged("t1", with: "calls", lamport: 3), projectMovedToContext("p1", toContext: "work", lamport: 4),
      ]

    #expect(LibraryState.replay(events).tags(of: TaskID("t1")).isEmpty)
  }

  @Test("tags are found by name in a context, ignoring case")
  func tagsAreFoundByNameIgnoringCase() {
    let state = LibraryState.replay(work)

    #expect(state.tag(named: "CALLS", in: .default)?.id == TagID("calls"))
    #expect(state.tag(named: "calls", in: ContextID("work")) == nil)
  }

  @Test(
    "a context counts the open tasks of each of its tags, zero for a tag no open task carries",
    .scenario("tags", "Counts"))
  func aContextCountsTheOpenTasksOfEachTag() {
    let events =
      work + [
        captured("t3", "pay tax", lamport: 1), tagCreated("home", "home", lamport: 2),
        tagged("t1", with: "calls", lamport: 3), tagged("t3", with: "calls", lamport: 3), completed("t3", lamport: 4),
      ]

    let counts = LibraryState.replay(events).taskCounts(ofTagsIn: .default)

    #expect(counts == [TagID("calls"): 1, TagID("home"): 0])
  }

  @Test("the same events in any order give the same state")
  func theSameEventsInAnyOrderGiveTheSameState() {
    let events =
      work + [
        tagged("t1", with: "calls"), untagged("t1", from: "calls"),
        tagged("t1", with: "calls", id: "again", lamport: 4),
      ]

    #expect(LibraryState.replay(events) == LibraryState.replay(Array(events.reversed())))
    #expect(LibraryState.replay(events + events) == LibraryState.replay(events))
  }
}
