# Design

## Context

`reveal(minute:on:)` in `LibraryViewModel+Entries.swift` is the one place that shows a block: it shows the day (`showDay`)
and bumps a reveal request the hour grid answers by scrolling. It never changes `section`, so from Projects the request goes
nowhere visible. The calendar icon's popover is a graphical `DatePicker` whose `onChange` makes the block; with today already
selected, clicking today does not change the binding, so `onChange` never fires.

## Goals / Non-Goals

**Goals:** one click on an entry's date, times or calendar icon ends with its block shown and selected on the Today grid,
from any view; today can be chosen from the popover.

**Non-Goals:** a different picker; remembering the view to come back to; any write to the log.

## Decisions

- **The reveal shows Today.** When the section is not Today, or Today is in Review mode, `reveal` calls `show(.today)` (which
  drops the filter, the open card and the selection), then selects the task and then shows the day and the reveal request. The
  task is passed in, so `reveal(minute:on:of:)` has one more parameter and both callers (`scheduleFromEntry`, `showBlock`)
  give their task. When Today in Plan mode is shown already, the section is not touched and the task is selected as well.
- **Selected means `selection = taskID`.** That is what a click on a block does, so the block is highlighted, its card is
  shown in the last column and Previous and Next Day, undo and the menus work from it. No new state.
- **Today and Tomorrow buttons in the popover**, above the picker, each calling the same `scheduleFromEntry` with
  `library.today` or the day after, then closing. They are the way to choose a day the picker already shows; the picker stays
  for every other day. Tomorrow is there because it is the next most common choice, and costs a button.
- **Order.** The block is made first (one undo step), then the view changes, so a day with no room changes nothing at all,
  neither the data nor the view (as the spec already says for "Nothing made").

## Risks / Trade-offs

- Leaving Projects loses the place in the column browser. `show(.today)` does that for every navigation; coming back through
  the task's project (`showInProjects`) restores it.
- The selection is dropped by `show(.today)` and set again, so a bulk selection is replaced by the one task.
