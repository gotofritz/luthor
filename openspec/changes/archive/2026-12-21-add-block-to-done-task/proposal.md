## Why

`series-planned-date` (built in the same PR) made a done standalone task keep its History when it is converted to
multiple mode, but nothing in the app reaches that: a completed task's card is read-only and its blocks offer no Add
Another Block. The one natural place to meet it is the block of a done task on Today, where the user wants to say "I
did this, and I want to do some more of it". That is the same move a multiple task already makes (done entries and an
open one to come), so Add Another Block on a done standalone task should make the conversion itself.

## What Changes

- Add Another Block is offered on the block of a completed standalone task, and on the row of a completed standalone
  task that has no block.
- Choosing it converts the task to multiple mode, turns what was done into a ticked entry of its History (the day, and
  the start and length of its done block), reopens the task, and adds an unticked entry with a new, open block on the
  day shown.
- Converting no longer happens by changing the mode of a completed task: setting the mode of a completed task is
  refused, as it is for any task that is not open. The first-entry rule moves into this action; converting an open
  standalone task still adds no entry.
- Add Another Block stays not offered for a completed task already in multiple mode (it is reopened first).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `day-calendar`: MODIFIES "Add Another Block on a finished block" (a completed task in multiple mode still gets none),
  and ADDS "Add Another Block on a completed standalone task" (offered, and what choosing it does).
- `repeating-tasks`: REMOVES "Converting to multiple keeps the task as its first entry" and ADDS "Converting an open
  task to multiple adds no entry" (changing the mode of a completed task is refused; the done case is the
  day-calendar action).

## Impact

- `Commands+Entries.swift` (`setMode` goes back to open tasks only), a new command beside `addBlock` in
  `Commands+Blocks.swift` that does the conversion, entry, reopen and new block as one step, and
  `LibraryViewModel+Blocks.swift` (`canAddAnotherBlock`, `addAnotherBlock`), with the menu items in `DoneViews.swift`
  and the plan's done row.
- Undo: one Undo takes all of it back, so each event it writes needs an inverse.
- `docs/guide.md` (Add Another Block on Today), `docs/event-reference.md` ("Repeating tasks": the events written).
- No new event type and no new field: `TaskModeSet`, `EntrySet`, `BlockSet`, `TaskReopened` already carry it.
