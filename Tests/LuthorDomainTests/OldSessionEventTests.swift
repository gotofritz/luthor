import LuthorDomain
import LuthorTestSupport
import Testing

@Suite("When a log holds sessions from an older build")
struct OldSessionEventTests {
  private let planned = [
    captured("t1", "write report", lamport: 1), estimated("t1", as: 60, lamport: 2),
    scheduled("t1", on: "2026-10-20", lamport: 3), startSet("t1", 540, on: "2026-10-20", lamport: 4),
  ]

  @Test("they are no longer read: the task keeps its whole block")
  func theyAreNotRead() {
    let state = LibraryState.replay(planned + [sessionSet("s1", "t1", 600, 30, on: "2026-10-20", lamport: 5)])

    let plan = state.plan(for: .default, on: date("2026-10-20"), today: date("2026-10-20"))
    #expect(plan.entries.first?.minutes == 60)
    #expect(plan.layout().slots.map(\.end) == [600])
  }

  @Test("they are no longer carried over by a compaction, and there is nothing to take back")
  func nothingToCarryOrUndo() {
    #expect(!sessionSet("s1", "t1", 600, 30, on: "2026-10-20").payload.isBeyondExport)
    #expect(!sessionRemoved("s1").payload.isBeyondExport)
    #expect(
      LibraryState.replay(planned).undoStep(for: [sessionSet("s1", "t1", 600, 30, on: "2026-10-20").payload]) == nil)
  }
}
