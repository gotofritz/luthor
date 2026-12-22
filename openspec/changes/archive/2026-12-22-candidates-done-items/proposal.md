# Proposal

## Why

Issue #332. Looking at a block on the hour grid, the middle column (the candidates) says nothing about the task the block
belongs to: the task is in the plan or done, so it is not a candidate, and the list has no place for done work. The user
sees three columns, the grid, the candidates and the card, and only two of them know about the task. The list also has no
way to show or hide done items, and the row of the task being looked at is not brought into view.

## What Changes

- The candidates list of Today gets a **Done** section after the candidates (and the leftovers): the tasks that were completed
  on the day shown, and the open tasks that have a ticked block on it. Rows are dimmed, with the title struck through, one
  for each task, and they select, show their card and highlight as any row does.
- The header popover of the list gets a **Show done items** tick (the same popover that holds the columns and sorting). It is
  on to begin with and kept per device, like the other choices of a header. Off, the section is hidden.
- When a task is selected from outside the list (a block or done block clicked on the grid, or a task found from its card),
  its row, in any section, is **scrolled into view** and highlighted.
- Out of scope: showing each ticked entry as a row of its own (a task is one row, as in every list), the completed window
  of the other lists (unchanged), and what makes a task a candidate (`plan-by-entries`, #331, decides when a task with an
  entry still to do is a candidate or in the plan).

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `day-planning`: two new requirements, "Done items in the candidates list" and "The selected row is in view".

## Impact

- `Sources/LuthorDomain` (`LibraryState+Planning.swift` or a small `DayPlan` field for the day's done tasks, which the plan
  already carries as `done`), `Sources/LuthorViewModels` (the list's done rows, the Show done setting kept per device through
  the same callback style as the completed windows), `App/Luthor/TodayView.swift`, `ListSortHeader.swift`, `PlanRowView.swift`,
  `docs/guide.md`, `docs/ui-reference.md`. No event or log change.
