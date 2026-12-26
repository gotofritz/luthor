# Tasks

## 1. Planning promotes a someday task

- [x] 1.1 Write failing tests for planning a someday task from `plan`/`schedule`, `scheduleFromEntry` and `moveToDay` (it ends with no priority and on the day) and for undo restoring the someday priority and the empty day, tagged `.scenario("day-planning", "A someday task")`, `.scenario("entries-and-steps", "A someday task")` and `"A someday task is promoted in one step"`; replace the tests of the `someday` refusal (`PlanningCommandTests`, `ShowEntryBlockInTodayTests`); verify they fail for the right reason with `make test ARGS="--filter <name>"`
- [x] 1.2 Promote in `Commands+Planning.swift`, `Commands+PlanEntry.swift` and `Commands+BlockSizing.swift` instead of throwing, remove `CommandError.someday`, and verify the new tests and the undo round-trip tests pass

## 2. Candidates include someday tasks

- [x] 2.1 Write failing tests: a clarified someday task is a candidate after all others; a someday task in a parallel project is a candidate; one a sequential project holds back is not; a someday task with a deadline stays last, tagged with the new `day-planning` scenarios and "A someday task with a deadline"; remove the traits of the removed "A someday task is no candidate" and "Someday is not offered" and verify the new tests fail
- [x] 2.2 Change the candidate filter in `LibraryState+Planning.swift` and add the project-side variant of next actions in `ContextState.swift`, and verify the tests pass and `make architecture` is clean
- [x] 2.3 Update the "sending it to someday" tests (`DayPlanTests`, `TodayFlowTests`) for the task being a candidate, last, and verify them

## 3. The Do submenu

- [x] 3.1 Write failing view-model tests: `doDays` is today then each of the next seven days; `doOn` plans one and several tasks for a later day whichever day is shown, with no start time, and today keeps the time now; tagged with the new `calendar-view` scenarios; verify they fail
- [x] 3.2 Add `doOn` and `doDays` to `LibraryViewModel+Today.swift`, make `doToday` call `doOn`, replace the Do Today button in `ColumnBrowserView.swift` with the Do submenu (Today, Tomorrow, then weekday and date), and verify the tests pass and the app target builds in CI

## 4. Docs and checks

- [x] 4.1 Update `docs/guide.md` (the Someday definition, Today, Prios and "Send to Someday" text, and the Do Today paragraph) to say planning promotes, Today lists One day tasks last and Do is a submenu of the coming days, and verify no line says a One day task cannot be planned or still names Do Today
- [x] 4.2 Run `make qa` (lint, `make specs`, tests with the coverage gate, app build where available) and verify it passes; if no Swift toolchain is available, say so and let CI report

## Workflow follow-up

- After the proposal is accepted: apply, then archive the change (`/openspec-archive-change`) in the same PR before it is marked ready.
