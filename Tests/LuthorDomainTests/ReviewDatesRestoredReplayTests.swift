import LuthorDomain
import LuthorTestSupport
import Testing

private let projects = [
  projectCreated("p1", "Move house", on: "2026-10-12", lamport: 1),
  projectCreated("p2", "Learn Swift", on: "2026-10-14", lamport: 1),
]

@Suite("When the review days of a project are put back")
struct ReviewDatesRestoredReplayTests {
  private let reviewed = projects + [projectReviewed("p1", on: "2026-10-19"), reviewDateSet("p1", to: "2026-11-02")]

  @Test("both days are set as given")
  func bothDaysAreSetAsGiven() {
    let events =
      reviewed + [reviewDatesRestored("p1", lastReviewed: "2026-10-12", nextReview: "2026-11-09", lamport: 5)]
    let state = LibraryState.replay(events)

    #expect(state.lastReviewDate(of: TaskID("p1")) == date("2026-10-12"))
    #expect(state.chosenReviewDate(of: TaskID("p1")) == date("2026-11-09"))
  }

  @Test("a day left out is cleared, so the next review counts from the creation day again")
  func aDayLeftOutIsCleared() {
    let state = LibraryState.replay(reviewed + [reviewDatesRestored("p1", lamport: 5)])

    #expect(state.lastReviewDate(of: TaskID("p1")) == nil)
    #expect(state.chosenReviewDate(of: TaskID("p1")) == nil)
    #expect(state.nextReviewDate(of: TaskID("p1")) == date("2026-10-19"))
  }

  @Test("a project that is not open is ignored")
  func aProjectThatIsNotOpenIsIgnored() {
    let events = reviewed + [projectDropped("p1", lamport: 4), reviewDatesRestored("p1", lamport: 5)]

    #expect(LibraryState.replay(events).lastReviewDate(of: TaskID("p1")) == date("2026-10-19"))
  }
}
