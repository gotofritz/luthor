import LuthorDomain
import LuthorTestSupport
import Testing

// Two projects in the default context: "Move house" and "Learn Swift", plus one in Work.
private let projects = [
  contextCreated("work", "Work", lamport: 0),
  projectCreated("p1", "Move house", on: "2026-10-12", lamport: 1),
  projectCreated("p2", "Learn Swift", on: "2026-10-14", lamport: 1),
  projectCreated("w1", "Launch", context: "work", on: "2026-10-12", lamport: 1),
]

private let monday = date("2026-10-19")

@Suite("When a project is dropped")
struct ProjectStatusReplayTests {
  @Test("a dropped project leaves the open projects and is listed as dropped")
  func aDroppedProjectIsListedAsDropped() {
    let context = LibraryState.replay(projects + [projectDropped("p2")]).context(.default)

    #expect(context.projects.map(\.id) == [TaskID("p1")])
    #expect(context.completedProjects.map(\.item.id) == [TaskID("p2")])
    #expect(context.completedProjects.map(\.isDropped) == [true])
  }

  @Test("a drop event for a project that is not open changes nothing")
  func aDropEventForAProjectThatIsNotOpenChangesNothing() {
    let state = LibraryState.replay(projects + [projectDropped("ghost")])

    #expect(state.context(.default).projects.map(\.id) == [TaskID("p1"), TaskID("p2")])
    #expect(state.context(.default).completedProjects.isEmpty)
  }

  @Test(
    "a dropped project hands out no next actions, nor do its sub-projects",
    .scenario("weekly-review", "No next actions"))
  func aDroppedProjectHandsOutNoNextActions() {
    let events = [
      projectCreated("p1", "Move house", lamport: 1), projectCreated("p2", "Pack", under: "p1", lamport: 1),
      projectCreated("p3", "Learn Swift", lamport: 1),
      captured("t1", "pack boxes", lamport: 1), moved("t1", to: "p2", lamport: 2),
      captured("t2", "book a van", lamport: 1), moved("t2", to: "p1", lamport: 2),
      captured("t3", "read a book", lamport: 1), moved("t3", to: "p3", lamport: 2),
    ]

    let active = LibraryState.replay(events).context(.default)
    let dropped = LibraryState.replay(events + [projectDropped("p1")]).context(.default)

    #expect(Set(active.nextActions.map(\.id)) == [TaskID("t1"), TaskID("t2"), TaskID("t3")])
    #expect(dropped.nextActions.map(\.id) == [TaskID("t3")])
  }

  @Test("a dropped sub-project hands out nothing while its parent still does")
  func aDroppedSubProjectHandsOutNothing() {
    let events = [
      projectCreated("p1", "Move house", lamport: 1), projectCreated("p2", "Pack", under: "p1", lamport: 1),
      captured("t1", "pack boxes", lamport: 1), moved("t1", to: "p2", lamport: 2),
      captured("t2", "book a van", lamport: 1), moved("t2", to: "p1", lamport: 2),
      projectDropped("p2"),
    ]

    let context = LibraryState.replay(events).context(.default)

    #expect(context.nextActions.map(\.id) == [TaskID("t2")])
  }

  @Test("dropping a project drops the tasks and sub-projects open in it")
  func droppingAProjectDropsWhatIsOpenInIt() {
    let events = [
      projectCreated("p1", "Move house", lamport: 1), projectCreated("p2", "Pack", under: "p1", lamport: 1),
      captured("t1", "pack boxes", lamport: 1), moved("t1", to: "p2", lamport: 2),
      captured("t2", "book a van", lamport: 1), moved("t2", to: "p1", lamport: 2),
      projectDropped("p1"),
    ]

    let context = LibraryState.replay(events).context(.default)

    #expect(context.openTasks.isEmpty)
    #expect(context.projects.isEmpty)
    #expect(context.completedTasks.map(\.item.id) == [TaskID("t1"), TaskID("t2")])
    #expect(context.completedTasks.map(\.isDropped) == [true, true])
    #expect(context.completedTasks.map(\.completedWith) == [TaskID("p1"), TaskID("p1")])
  }

  @Test("a dropped project's tasks are not candidates for Today")
  func aDroppedProjectsTasksAreNotCandidates() {
    let events = [
      projectCreated("p1", "Move house", lamport: 1),
      captured("t1", "pack boxes", lamport: 1), moved("t1", to: "p1", lamport: 2),
    ]
    func candidates(_ more: [EventEnvelope]) -> [TaskID] {
      LibraryState.replay(events + more).plan(for: .default, on: monday, today: monday).candidates.map(\.task.id)
    }

    #expect(candidates([]) == [TaskID("t1")])
    #expect(candidates([projectDropped("p1")]).isEmpty)
  }

  @Test("a dropped project is not reviewed and its review days are ignored")
  func aDroppedProjectIsNotReviewed() {
    let dropped = projects + [projectDropped("p1")]

    let state = LibraryState.replay(dropped + [projectReviewed("p1", on: "2026-10-20", lamport: 4)])

    #expect(state.nextReviewDate(of: TaskID("p1")) == nil)
    #expect(state.lastReviewDate(of: TaskID("p1")) == nil)
    #expect(state.projectsDueForReview(in: .default, today: monday).isEmpty)
  }

  @Test("reopening a dropped project brings back what its drop took along", .scenario("weekly-review", "Reopened"))
  func reopeningADroppedProjectBringsBackWhatItTook() {
    let events =
      projects + [
        captured("t1", "pack boxes", lamport: 3), moved("t1", to: "p1", lamport: 4), projectDropped("p1", lamport: 5),
        projectReopened("p1", lamport: 6),
      ]

    let context = LibraryState.replay(events).context(.default)

    #expect(context.projects.map(\.id) == [TaskID("p1"), TaskID("p2")])
    #expect(context.openTasks.map(\.id) == [TaskID("t1")])
    #expect(context.completedProjects.isEmpty)
    #expect(context.completedTasks.isEmpty)
  }
}
