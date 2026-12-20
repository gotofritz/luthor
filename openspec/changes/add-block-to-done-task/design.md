# Design

## Context

`setMode` takes an open task only, but `series-planned-date` let it also take a completed standalone one, to make the
first History entry. Nothing in the app calls it that way. Today `canAddAnotherBlock` is false for any task not open,
`addBlock(forTask:)` and `reopen` are separate commands, and the view model runs one command per user action so that
one Undo takes the action back (`perform`). A completed standalone task's block is ticked (completing keeps blocks
where they were) and its completion day is `completedDays`.

## Goals / Non-Goals

**Goals:**
- Reach the done-to-multiple conversion from the one place a user meets it, with one Undo.
- Keep `setMode` open-only again, so there is one way in.

**Non-Goals:**
- Converting a completed task that repeats or is in multiple mode: it is reopened as before.
- A card for a completed task stays read-only.

## Decisions

- **One command, `addBlockToCompleted(taskID:on:start:end:)`** in `Commands+Blocks.swift`, next to `addBlock`. It
  writes, in order: `TaskModeSet` (multiple), `EntrySet` (ticked, "Done", the completion day, and the done block's
  start and minutes, if any), a `BlockSet` that points the done block at that entry (unchanged times and tick),
  `TaskReopened`, then what `addBlock` writes for an open multiple task (the unticked dash entry, the open block,
  planning for the day if unplanned). One command means one list of events, so the view model's `perform` makes one
  Undo step. Alternative: three view model calls; rejected, because each would be its own Undo.
- **The entry takes the block's times**, as finishing an occurrence does (`finishOccurrence`), so the History line
  reads like any other. With no block there are no times, as for a done task with no block.
- **Undo** needs an inverse for each event written. `TaskModeSet`, `EntrySet` and `TaskReopened` already have one;
  the `BlockSet` that links the block to the entry is a change to an existing block, which the undo of a block's
  entry link already covers; the test "every command round-trips" gets a case for this command.
- **Which block**: a completed standalone task has at most one open-or-ticked block it was done with; if it has
  several ticked ones the one chosen on is linked, the others stay as history.

## Risks / Trade-offs

- A completed task disappears from the done list and is open again, as Reopen does. That is what "I want to do more
  of it" means; no separate confirmation.
- If the day shown has no room for the new block, nothing is written (as `addAnotherBlock` does today), so the task
  is not left half converted.
