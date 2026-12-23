# Design

## Context

`Commands.removeEntry` writes one `EntryRemoved`. The reducer drops the entry from the task and leaves blocks alone, so a
block's `entryID` can name an entry that is gone. `Commands.removeBlock` writes `BlockRemoved` for one block.

## Goals / Non-Goals

**Goals:** removing an entry leaves no block for it on any day; one undo step brings both back.

**Non-Goals:** cleaning blocks of entries removed earlier (a one-off migration would be needed and the log is never rewritten
for this); changing what removing a block does; a new event.

## Decisions

- **The command writes the removals, the reducer stays as it is.** `removeEntry` finds the blocks whose `entryID` is the
  entry, in any state, and writes a `BlockRemoved` for each before the `EntryRemoved`. Replay of an old log is unchanged
  (events are frozen and the reducer must keep reading them), and a second device that removes the same entry at the same
  time just sets aside the removals it does not find.
- **Ticked blocks go too.** A ticked block is the record of time spent on that entry; removing the entry removes what it
  recorded, as ticking a block and its entry go together. If you would rather keep done blocks, say so and the proposal
  changes to open blocks only.
- **Undo** reverses the events in order, so the entry comes back before its blocks (the order they are written is the
  blocks first, then the entry). Redo is the same events again.

## Risks / Trade-offs

- Removing a ticked entry deletes logged time from the review of its day (the minutes of its ticked entries and blocks).
  Undo restores it.
