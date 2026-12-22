# Design

## Context

`DayPlan.done` already lists, for the day shown, the completed tasks that had a place on it. It feeds the grid, and
`doneTasksOnTheDay(besides:)` makes those tasks selectable. The candidates list (`TodayView.candidateList`) shows leftovers
and `plan.candidates` only. The header popover (`ListSortHeader`) offers columns, and a completed window for the lists
`listsCompleted(ofList:)` names; Today's candidates is not among them.

## Goals / Non-Goals

**Goals:** the task behind a block is in the middle column; done items can be hidden; the selected row is in view.

**Non-Goals:** a row for each entry or block; the completed window of Today (a window is about days, and this list is about the
one day shown); the rule for who is a candidate.

## Decisions

- **The Done section is the day's done tasks, not a window.** The list is about the day shown, so "done" means done on that
  day: completed on it (what `DayPlan.done` holds) plus open tasks with a ticked block on it. The plan gains the second kind
  as `doneBlocks`' tasks, derived with the blocks it already reads; no new state. The existing completed window stays for the
  lists about all of a project's history.
- **One tick, `showDoneItems`, kept per device** like the columns of a list (`onListColumnsChanged`): on by default, so the
  task behind a block is there without a choice. Off hides the section.
- **Dimmed and struck through** is the look a completed task already has in the other lists (`PlanRow` kind `.done`); the row
  keeps its checkbox state, so ticking it again reopens the task as it does there.
- **Scrolling is the view's job, driven by the selection.** The view model says which row is selected (it already does); the
  list scrolls to it when the selection changes and the row is not on screen, with `ScrollViewReader`. A selection made in the
  list itself does not scroll (the row is under the pointer already).

## Risks / Trade-offs

- A task with ticked blocks on several days is in the Done section of each of them. That is the meaning of "done on the day".
- With #331 a task with a ticked block and an entry still to do is in the plan too; it then shows in the plan and in Done,
  once in each, which is what the user sees on the grid (a done block and a stretch).
