# Tasks

Each group starts with the failing test that carries the `.scenario` trait (see the tdd skill), then the code. The
scenarios are in `specs/`; the decisions are in `design.md`.

## 1. A task has no mode

- [x] 1.1 Replace the mode tests in `EntryReducerTests` and `TaskModeWireTests` with: a `TaskModeSet` in any form
  (`standalone`, `multiple`, `steps`, `series`) replays as no change and is not counted as ignored; run them and see
  them fail, then make `LibraryState+Entries` apply nothing for it and remove `TaskItem.mode`, `mode(of:)`,
  `storedMode(of:)`, `isMultiple` and `Commands.setMode`. Verify `swift test --filter EntryReducer` and the golden log
  test, which must still replay `golden-log.jsonl` to `golden-state.yaml` with its `mode:` lines removed.
- [x] 1.2 Raise `StateSnapshotFile.revision`; test that a snapshot of the old revision is not trusted. Verify
  `swift test --filter StateSnapshot`.
- [x] 1.3 `LibraryExport` stops writing `mode`, `LibraryText` reads a `mode` key and drops it, `Commands+Import` stops
  writing `TaskModeSet`, and the compactor carries no mode; tests for "What an export carries" (a file with `mode` still
  imports) and "What a compaction keeps". Verify `swift test --filter LibraryText` and `--filter LogCompactor`.
- [x] 1.4 `Undo+Structure` loses the `TaskModeSet` inverse; the undo round trip test no longer lists it. Verify
  `swift test --filter UndoRoundTrip`.

## 2. Completing and logging

- [x] 2.1 Tests for "Ticking a task" and "Task finished" in `task-completion` and `entries-and-steps`: a task with entries
  is completed with its unticked entries dropped, a task with a rule finishes its occurrence, Task finished completes a
  repeating task. Then `Commands.complete` and `finish` without the mode branch, `dropOpenEntries` for every task. Verify
  `swift test --filter Completion` and `--filter SeriesCommand`.
- [x] 2.2 Tests for "Log Done" (logged now, with a block, off the day, not offered for a task with a rule), then
  `Commands.logDone` on top of `finishOccurrence`. Verify `swift test --filter LogDone`.
- [x] 2.3 The repeating-tasks scenarios that spoke of a multiple task now speak of a rule: update the tests for
  "Finishing an occurrence", "Finishing and the day's plan" and "A repeating task is planned" and make them pass.
  Verify `swift test --filter RepeatingTask`.

## 3. Blocks, splitting and waiting

- [x] 3.1 Tests for "A task has any number of blocks" (a second open block is allowed) and "Blocks follow the estimate"
  for a plain task (a block sized by hand keeps its length), then remove `.standaloneHasBlock` and the standalone branch of
  `resizeBlocks`. Verify `swift test --filter Blocks` and `--filter BlockSizing`.
- [x] 3.2 Tests for "A block and its entry" (no entry made when a block is added with no free entry; the first tick makes
  the dash; ticking twice leaves one entry; removing a block leaves the entries), then `stepForNewBlock`, `tickBlockOnly`,
  `removeBlock` and `completeBlock`. Verify `swift test --filter BlockEntryLink` and `--filter StepBlock`.
- [x] 3.3 Tests for "Done for now and Finished" and "A tick on a block logs a sitting" for a task with no entries, then
  remove `defaultOutcome(ofBlock:)` and make `confirmBlock` Done for now. Verify `swift test --filter StepBlock`.
- [x] 3.4 Tests for "Add Another Block on a finished block" (offered with an open block too) and "Add Another Block on a
  completed task", then `addBlockToCompleted` without the mode event and `canAddAnotherBlock`. Verify
  `swift test --filter AddBlockToCompleted`.
- [x] 3.5 Tests for "Splitting a task into entries" for a plain task and for a task with entries (no mode event), then
  `splitIntoSteps`. Verify `swift test --filter Split`.
- [x] 3.6 Tests for "Waiting for someone" (no mode written; undo is one step), then `delegate` and `reclaim`. Verify
  `swift test --filter Delegat`.
- [x] 3.7 Placing a task on a day moves its one open block from another day and adds a block otherwise: tests, then
  `Commands+Planning`. Verify `swift test --filter Planning`.

## 4. Review, filter and bulk edit

- [x] 4.1 Tests for "Done and not done" (an open task with an entry ticked that day is done) and "Ended blocks" (every
  block Done for now), then `LibraryState+Review`. Verify `swift test --filter DayReview` and `--filter ReviewBlock`.
- [x] 4.2 Remove the mode from `TaskFilter`, `BulkEdit` and `BulkSummary`, with the tests for "What a filter keeps open
  tasks" and "Applying an edit to every selected task". Verify `swift test --filter TaskFilter` and `--filter BulkEdit`.

## 5. View models

- [x] 5.1 Tests, then code: `LibraryViewModel.complete`, `tickBlock`, `canAddAnotherBlock`, `stopNow`, `setTimes`
  (the estimate is no longer written from the times), `addEntry` (an entry added by hand starts unticked), `logDone`, and
  the removal of `mode(of:)`, `setMode`, `endsWithTaskFinished` and the Mode filter state. Verify
  `swift test --filter LuthorViewModelsTests`.
- [x] 5.2 Acceptance flows in `Tests/LuthorAcceptanceTests`: merge `EntryFlowTests`, `SeriesFlowTests` and the standalone
  parts of `BlockEntryFlowTests` into flows named for the user's steps (a task ticked, a sitting logged, a standing job
  logged, a done task gone on with). Verify `make test-acceptance`.

## 6. The app

- [x] 6.1 Remove `TaskModePicker`, the Repeat menu's "Make Multiple" and "Stop Being Multiple", the Mode filter chip and
  the bulk Mode field. The row tick and the planned-task tick are round with the tooltip told by the rule; a block's tick
  is the square box with Done for Now and Finished in its menu; Log Done is in the task's menu and on the Entries
  section, which shows on every open task and has Task Finished only for a task with a repeat rule. Verify `make app`
  builds (CI does it) and `make architecture` passes.

- [x] 6.2 Tests for "Scheduling from an entry" and "Editing an entry keeps its details in view" at the view model
  (`scheduleFromEntry`, one undo step, nothing written when already planned; the date and times are separate from the
  text), then the command and the row in `EntryViews`: the date as a button or the calendar icon with a day picker,
  the text alone going into editing. Verify `swift test --filter LibraryEntries` and `make app` builds.

- [x] 6.3 Move the estimate slider of a task's card under the Entries section with the label "Each block", and keep a project's
  where it is. Verify by the card's view model test for the order of its fields and `make app` builds.
- [x] 6.4 Remove the Planned for row and the Start row from the card and the bulk card, rename Due to Deadline in the card,
  the filter bar, the calendar and the menus. Verify `make app` builds and `make architecture` passes.

- [x] 6.5 Tests for "A block is named after its task and its entry" at the view model (`blockLabel`), then the grid, the
  finished blocks, their tooltips and drag pictures use it.

## 7. Plan entries, start date and the migration

- [x] 7.1 Tests for "A planned day is an entry" and "The plan and its entry stay in step" (planning, moving, taking off a
  day, an entry that is there, the entry's date planning the task, a task with a repeat rule untouched), then
  `syncPlanEntry` called from every command that changes a planned day. A test replays each planning command and checks
  the entry agrees with the plan. Verify `swift test --filter PlanEntry` and `--filter Planning`.
- [x] 7.2 Tests for removing the start date (a task with one is a candidate, a project's hold-back is gone, the export drops it,
  `TaskDeferUntilSet` replays as ignored with the golden log still replaying), then the code. Verify
  `swift test --filter StartDate` and the golden log test.
- [x] 7.3 The migration (`scripts/migrate-plan-entries.sh`, a thin wrapper over `Commands.addPlanEntries` and `PlanEntryMigration`, tested in Swift instead of a shell test): backs the log up first, appends the
  dash for each open planned task that lacks one, writes nothing on a second run, prints what it touched. Verify
  `make test` runs its test and a run on a copy of a synthetic log changes it once.

## 8. Docs

- [x] 8.1 Update `docs/guide.md` ("Cards", Deadline for Due, no Start or Planned for, "Repeating tasks", the block, Add Another Block and review sections, bulk
  edit), `docs/event-reference.md` (`TaskModeSet` and `TaskDeferUntilSet` read as ignored; the export's `mode` and start date), `docs/ui-reference.md`
  (the table, with the estimate under the entries; ask the developer for fresh screenshots of the card, the Today row and the filter bar, with made-up
  text), `README.md` and the AGENTS.md code map. Verify `make architecture` and read the guide against the specs.
- [x] 8.2 Edit the Purpose of `openspec/specs/entries-and-steps/spec.md` and `openspec/specs/repeating-tasks/spec.md` so they
  no longer say "mode". Verify by reading them.

## 9. Integration

- [x] 9.1 `make lint`, `make test` and `make coverage` pass (90% line coverage), and `make specs` finds a test for every
  scenario of the changed specs.
- [x] 9.2 Read `docs/guide.md` from "Cards" to the review against the running behaviour in the acceptance flows, and
  list for the user what changes for tasks that were multiple (the row tick completes them; Log Done is the old tick).

## Workflow follow-up

- Delete `scripts/migrate-plan-entries.sh` once the user has run it.
- Archive the change in the same PR (`/openspec-archive-change`), before marking it ready for review.
- In one mechanical commit after archiving, rename the scenarios whose names still say standalone, series, steps or
  multiple, with their `.scenario` traits.
- Say in the PR that the docs check was done.
