import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When two libraries differ in the plan of the days")
struct PlanDifferenceTests {
  private func state(withStartsFor ids: [String]) -> LibraryState {
    var events = [EventEnvelope]()
    var lamport: UInt64 = 1
    for id in ids + ["other"] {
      events.append(captured(id, "task \(id)", id: "c\(lamport)", lamport: lamport))
      events.append(scheduled(id, on: "2026-10-20", id: "s\(lamport)", lamport: lamport + 1))
      lamport += 2
    }
    for id in ids {
      events.append(startSet(id, 540, on: "2026-10-20", id: "m\(lamport)", lamport: lamport))
      lamport += 1
    }
    return LibraryState.replay(events)
  }

  @Test("the start times that differ are counted and the first ones named")
  func startTimesAreCounted() {
    let with = state(withStartsFor: ["t1", "t2", "t3"])
    let without = state(withStartsFor: [])

    let difference = with.firstDifferenceInPlanAndReview(from: without)

    #expect(difference == "the start times differ (3 of 3 entries; first: t1, t2, t3)")
  }

  @Test("only the first three are named")
  func onlyThreeAreNamed() {
    let with = state(withStartsFor: ["t1", "t2", "t3", "t4", "t5"])
    let without = state(withStartsFor: [])

    let difference = with.firstDifferenceInPlanAndReview(from: without)

    #expect(difference == "the start times differ (5 of 5 entries; first: t1, t2, t3)")
  }
}
