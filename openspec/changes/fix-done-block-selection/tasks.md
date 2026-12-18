# Tasks

## 1. Select a finished block

- [ ] 1.1 Failing view-model test, tagged `day-calendar` / "Card of a completed task": a completed task with a block on
      today is in Today's list, marked completed and reopenable, and `selectedTask` finds it once selected. Then add
      `plan.done` tasks to Today's list. Verify with `swift test --filter` on the new test
- [ ] 1.2 Failing test, tagged "Card of a ticked block's task": the task of a ticked block of an open task is selectable
      and its card is editable. Verify it passes with 1.1's change, or fix what keeps it failing
- [ ] 1.3 Click and highlight on `DoneBlockView` (selection like a planned block, a double-click opens Edit Times);
      keep it locked ("Not dragged", with its test). No UI tests: verify the view model's state in the test and the app
      builds in CI (`make app`)

## 2. Edit Times on a finished block

- [ ] 2.1 Failing domain tests, tagged "A completed standalone task", "A ticked block of a series", "A ticked block of
      steps" and "The estimate stays": `updateBlock` on a ticked block also rewrites its ticked entry's start and
      length; one Undo takes both. Then implement in `Commands+Blocks.swift`
- [ ] 2.2 Failing view-model test: `timesForm(ofBlock:)` and `applyTimes(_:toBlock:)` work for a block in `planDone`,
      with no split offered. Then extend `LibraryViewModel+Split.swift`
- [ ] 2.3 Add Edit Times… to the done block's menu (`DoneViews.swift`, `DayCalendarView.swift`) and verify `make app` builds

## 3. Add Another Block on a finished block

- [ ] 3.1 Failing tests, tagged "A ticked block of a series", "A standalone task" and "A completed task": a rule
      `canAddAnotherBlock(onFinished:)` (steps or series, still open). Then add it and the menu item, and verify the tests pass

## 4. Docs and archive

- [ ] 4.1 Update `docs/guide.md` ("Done tasks" and "Blocks of a task") and the code map in `AGENTS.md` if a file is
      added; verify `make architecture` passes
- [ ] 4.2 `make lint` and `make test`, then archive the change (`/openspec-archive-change`) in the PR that builds it, and
      check `make specs` passes with the tags

## Workflow follow-up

- UI parts cannot be run here: ask for a screenshot of a done block's menu after merge if it should enter `docs/ui-reference.md`.
