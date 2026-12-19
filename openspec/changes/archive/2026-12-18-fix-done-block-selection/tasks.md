# Tasks

## 1. Select a finished block

- [x] 1.1 Failing view-model test, tagged `day-calendar` / "Card of a completed task": a completed task with a block on
      today is in Today's list, marked completed and reopenable, and `selectedTask` finds it once selected. Then add
      `plan.done` tasks to Today's list. Verify with `swift test --filter` on the new test
- [x] 1.2 Failing test, tagged "Card of a ticked block's task": the task of a ticked block of an open task is selectable
      and its card is editable. Verify it passes with 1.1's change, or fix what keeps it failing
- [x] 1.3 Click and highlight on `DoneBlockView` (selection like a planned block, a double-click opens Edit Times).
      No UI tests: verify the view model's state in the test and the app builds in CI (`make app`)

## 2. Edit Times on a finished block

- [x] 2.1 Failing domain tests, tagged "A completed standalone task", "A ticked block of a series", "A ticked block of
      steps" and "The estimate stays": `updateBlock` on a ticked block also rewrites its ticked entry's start and
      length; one Undo takes both. Then implement in `Commands+Blocks.swift`
- [x] 2.2 Failing view-model test: `timesForm(ofBlock:)` and `applyTimes(_:toBlock:)` work for a block in `planDone`,
      with no split offered. Then extend `LibraryViewModel+Split.swift`
- [x] 2.3 Add Edit Times… to the done block's menu (`DoneViews.swift`, `DayCalendarView.swift`) and verify `make app` builds

## 3. Drag a finished block

- [x] 3.1 Failing pure tests, tagged "Dropped on another finished block" and "Something dropped on a finished block":
      `DayPlan.layout(movingBlock:)` with a finished block moving, whether the block is ticked or a completed task's
      block in `done`, lays it at the drop minute past the other finished blocks and events, and the open blocks go
      round it. Then change the layout, and verify the existing layout tests still pass
- [x] 3.2 Failing view-model tests, tagged "Dragged to a new time" and "Dragged ticked block of a series":
      `previewBlock` and `moveBlock` accept a finished block (`block(_:movedTo:)` stops refusing it), the entry
      follows, and one Undo takes both. Then implement in `LibraryViewModel+Blocks.swift`
- [x] 3.3 `onDrag` on `DoneBlockView` for a block with an ID, with the same payload and label as a planned block;
      verify `make app` builds in CI. A start-only done slot has no block ID and is not draggable

- [x] 3.4 Failing view-model tests, tagged "Reopened from the block of a completed task" and "Unticked from a ticked
      block": `undoFinished(_:block:)` reopens a completed task and unticks the block of an open one; the done
      block's tick and menu use it. Verify the tests pass

## 4. Add Another Block on a finished block

- [x] 4.1 Failing tests, tagged "Offered on a ticked block of an open series", "A standalone task" and "A completed task": a rule
      `canAddAnotherBlock(onFinished:)` (steps or series, still open). Then add it and the menu item, and verify the tests pass

## 5. Docs and archive

- [x] 5.1 Update `docs/guide.md` ("Done tasks" and "Blocks of a task", which say a done block is locked and cannot be
      dragged, and "Hovering a block" and the drag text if they say so) and the code map in `AGENTS.md` if a file is
      added; verify `make architecture` passes
- [x] 5.2 `make lint` and `make test`, then archive the change (`/openspec-archive-change`) in the PR that builds it, and
      check `make specs` passes with the tags

## Workflow follow-up

- UI parts cannot be run here: ask for a screenshot of a done block's menu after merge if it should enter `docs/ui-reference.md`.
