# Tasks

Stacked on `drop-task-mode` (#330): start only once its code is built and archived, and rebase this branch onto main.

## 1. A task is on a day

- [ ] 1.1 Tests for "A task is on a day" (an entry, two entries on two days, a ticked entry, a completed task), then the derived
  index and `plannedDate(of:)` / `isOn(_:day:)` in `LibraryState`, with `scheduledDates` kept for old events only until 2.1.
  Verify `swift test --filter PlannedDays`.
- [ ] 1.2 A performance test on `syntheticLog(years: 5)` that reads a day's plan, and `make bench` within its budget.

## 2. Planning writes entries

- [ ] 2.1 Tests for "Putting a task on a day" (planned, an entry takes the day, moved, same day, someday, delegated, taken off), then
  `putOnDay` behind `schedule`, `unschedule`, `plan`, `moveToDay`, the review's defer and Add to Plan, with no command writing
  `TaskScheduled` or `TaskUnscheduled`. Verify `swift test --filter Planning` and `--filter DayReview`.
- [ ] 2.2 `TaskScheduled` and `TaskUnscheduled` replay as ignored for the plan and still fill `reviewRecords.plannedDays`; the golden
  log keeps its lines and `golden-state.yaml` is unchanged. Verify the golden log test, and add a check to
  `make architecture` that no command writes them.
- [ ] 2.3 Delete `syncPlanEntry`, remove "A planned day is an entry" and "The plan and its entry stay in step" (REMOVED deltas,
  once #330 is archived), raise `StateSnapshotFile.revision`. Verify `make test`.

- [ ] 2.4 Tests for "An entry with no block has a stretch" (next to done blocks, next to an open block, replaced by a block), then
  `DayPlan.layout` and `LibraryState.plan` drawing a stretch for each unticked entry dated the day with no block. Verify
  `swift test --filter DayPlan`.

## 3. A repeat and the Deadline

- [ ] 3.1 Tests for the repeating-tasks scenarios in `specs/repeating-tasks/spec.md` (finishing and skipping leave a Deadline
  alone, a repeat on an unplanned task, the rule counted from the previous occurrence, a Deadline with no repeat change), then
  delete `syncDue` and stop `advanceOccurrence`, `skipOccurrence` and `addBlock` writing `TaskDueSet`. Verify
  `swift test --filter RepeatingTask` and `--filter SeriesCommand`.
- [ ] 3.2 After `drop-task-mode` is archived, update the bulk-edit requirement "Applying an edit to every selected task": a repeat
  set on tasks with no due date no longer counts from when they are done. Verify `make specs`.

## 4. Docs

- [ ] 4.1 `docs/event-reference.md`, `docs/guide.md` ("Today": a task with several dated entries is on each day; "Repeating tasks": the Deadline is separate), the AGENTS.md
  invariants and code map. Verify `make architecture`.

## 5. Integration

- [ ] 5.1 `make lint`, `make test`, `make coverage` and `make specs` pass.

## Workflow follow-up

- Archive the change in the same PR (`/openspec-archive-change`), before marking it ready for review.
