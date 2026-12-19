# Proposal

## Why

A finished block on Today's calendar is a dead end: clicking it shows no card, and its menu offers only to reopen or
untick it. The user cannot look at what was done, correct the times it was logged at, or plan more time for a task that
is still open. This is [#321](https://github.com/gotofritz/luthor/issues/321) (P1).

## What Changes

- Clicking a finished block (a completed task, or a ticked block of a task that is still open) selects its task and
  shows its card. A completed task's card is read-only and offers Reopen, as it does everywhere else.
- Edit Times is offered on every finished block, standalone or series. Changing the times moves the block and changes
  what was logged: the ticked entry the block is for takes the new start and length.
- Add Another Block is offered on a finished block only for a task in steps mode or a series that is still open. It is
  never offered for a standalone task, ticked or not, and never for a completed task.
- A finished block can be dragged to another time, as a planned block can, with the same effect on the log as Edit
  Times: dragging is only another way to change the times. Nothing dropped on a finished block stays on it.
- Reopen reopens the task whose block is clicked, and Mark Block Not Done unticks the block of a task that is still
  open. Today the block of a completed task unticks only the block and leaves the task completed.
- No event changes: the existing `BlockSet` already carries a block's times, and the entry is changed with the existing
  `EntrySet`.

## Capabilities

### New Capabilities

- `day-calendar`: what the blocks on a day's calendar do when clicked or edited, starting with finished blocks. It
  owns this change's requirements, and is where the rest of the calendar's behaviour can be written down as it is
  specified.

### Modified Capabilities

None. `task-completion` and `repeating-tasks` describe what completing and finishing do, which does not change.

## Impact

- `docs/guide.md`: "Done tasks" and "Blocks of a task" say a done block is only reopened or unticked.
- Code: `LibraryViewModel+Presenting.swift` (Today's list), `LibraryViewModel+Split.swift` and `+Blocks.swift` (times
  form, entry follows the block), `Commands+Blocks.swift` (the entry follows an edited ticked block),
  `App/Luthor/DoneViews.swift` and `DayCalendarView.swift`.
- `AGENTS.md` code map, only if a file is added.
