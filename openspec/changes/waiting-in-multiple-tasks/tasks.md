# Tasks

## 1. Proposal

- [ ] 1.1 The user has accepted the proposal (open point: the wait is an entry only from the moment the task is multiple; the note a standalone task already holds is not converted)

## 2. Waiting writes an entry on a multiple task (tests first)

- [ ] 2.1 Domain tests in `PlanningCommandTests`: `delegate` and `reclaim` on a multiple task write an `EntrySet` (no tick, day or minutes, text "<day> waiting for <name>" / "<day> stopped waiting for <name>") and no notes; a standalone task still gets its notes; a standalone task made multiple while waiting keeps its note and gets the "stopped waiting" entry; planning a waiting multiple task writes the entry; Undo takes the entry away. Tag with the scenarios of `day-planning`; run them red
- [ ] 2.2 In `Commands+Planning.swift`, write the note or the entry by the task's mode; tests of 2.1 green
- [ ] 2.3 Test, red, then fix in `Commands+Blocks.swift` and `Commands+Split.swift`: a new block and a split take only an entry with `isDone == false`; scenario "A block passes an entry with no tick". Run the entry, block and split tests: all green
- [ ] 2.4 Acceptance test in `TodayFlowTests`: capture a task, wait for Sam, make it multiple, stop waiting; the Entries list ends with "stopped waiting for Sam" and the notes hold only the first line

## 3. The wait menu

- [ ] 3.1 View-model test, red, then green: a function on `LibraryViewModel` says Wait for… or Stop Waiting for a task (scenario "Wait menu while waiting")
- [ ] 3.2 `WaitMenuItems` in `App/Luthor/TodayView.swift` shows the one it says; `make app` is built by CI (no Xcode here)

## 4. Docs and archive

- [ ] 4.1 `docs/guide.md` ("Deciding" and "Cards"): the wait is a note on a standalone task and a plain entry on a multiple one; the menu offers one of the two; `docs/ui-reference.md` and `README.md` checked; `docs/event-reference.md` needs no change (no event or field changes)
- [ ] 4.2 `make lint` and `make test` pass (`make specs` included), the change is archived with `/openspec-archive-change`, and the PR is marked ready
