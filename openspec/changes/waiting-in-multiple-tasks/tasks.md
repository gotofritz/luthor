# Tasks

## 1. Proposal

- [x] 1.1 The user has asked for this design (waiting makes the task multiple; ticked entries; no notes). Still to be accepted before apply

## 2. Waiting makes the task multiple (tests first)

- [ ] 2.1 Domain tests in `PlanningCommandTests`, tagged with the `day-planning` scenarios, run red: `delegate` on a standalone task writes `TaskModeSet(multiple)` and a ticked `EntrySet` "waiting for Sam" dated `since`, no minutes, and no note; on a multiple task only the entry; the same person on the same terms writes nothing; `reclaim` writes the mode (if needed) and a ticked "stopped waiting for Sam" dated today; planning a waiting task does the same; existing notes untouched
- [ ] 2.2 In `Commands+Planning.swift`, replace the notes of `delegate` and `reclaim` by `setMode` and `addEntry`; the tests of 2.1 and the existing planning, repeat, block and review tests pass (those expecting the old notes are changed with the spec)
- [ ] 2.3 Undo tests (`UndoStepTests`, `UndoRoundTripTests`): undoing and redoing a delegate and a reclaim take the mode and the entry with the delegation
- [ ] 2.4 Review test: a task handed over today is in the Done column of today's review
- [ ] 2.5 Acceptance test in `TodayFlowTests`: capture a task, Wait for Sam, then Stop Waiting; the task is multiple and its Entries list holds both ticked entries, in order, and its notes are empty

## 3. The wait menu

- [ ] 3.1 View-model test, red, then green: a function on `LibraryViewModel` says Wait for… or Stop Waiting for a task (scenario "Wait menu while waiting")
- [ ] 3.2 `WaitMenuItems` in `App/Luthor/TodayView.swift` shows the one it says; `make app` is built by CI (no Xcode here)

## 4. Docs and archive

- [ ] 4.1 `docs/guide.md` ("Deciding", the card's Mode and Entries, the review's Done column): waiting makes the task Multiple and is written as entries, the menu offers one of the two; `docs/ui-reference.md` and `README.md` checked; `docs/event-reference.md` needs no change (no event or field changes)
- [ ] 4.2 `make lint` and `make test` pass (`make specs` included), the change is archived with `/openspec-archive-change`, and the PR is marked ready
