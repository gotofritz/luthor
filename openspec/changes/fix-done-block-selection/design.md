# Design

## Context

See proposal.md for why. What stands today:

- `DoneBlockView` (`App/Luthor/DoneViews.swift`) has no tap handler; planned blocks set `library.selection`.
- The card shown is `selectedTask`, found in `tasks`, the list `presentTasks` builds. For Today that is carry-over,
  plan entries, candidates and waiting tasks. `plan.done` is not in it, so the selection of a finished block finds
  nothing, and `presentCompletion` does not mark such a task completed (no Reopen line on the card).
- `timesForm(ofBlock:)` and `timesForm(ofTask:)` look only at `planSlots` and `planBlocks`.
- `Commands.updateBlock` writes a `BlockSet` and leaves the entry the block is for alone. `tickBlock` is what copies
  day, start and length into the entry, so an edited ticked block and its entry would disagree.
- A completed task's place on the day is its blocks on it (a completion pins the task's start, which `setStart` makes a
  block); an old log may hold a start with no block.

## Goals / Non-Goals

**Goals:**
- A finished block behaves like a planned one for clicking, Edit Times and, where allowed, Add Another Block.
- The entry log (History, Steps) stays true after a ticked block's times change.

**Non-Goals:**
- Dragging a finished block, which stays locked.
- Changing a completed task's completion day, or any event.
- A done slot with a start and no block (old logs): it has no block, so no Edit Times; it can be selected like the
  others.

## Decisions

**Today's list includes the done tasks.** `presentTasks` for `.today` adds the tasks of `plan.done`. That makes
selection find them and lets `presentCompletion` mark them completed with Reopen. Alternative: a second lookup in
`selectedTask` for done slots, which would special-case Today and leave the card without its completed state.

**The entry follows the block in the command, not the view model.** `Commands.updateBlock` also writes the `EntrySet`
that `tickBlock` writes, when the block is ticked and has a ticked entry, in the same command so one Undo takes both
(both events need an inverse in `Undo.swift`; a test proves it). Alternative: have the view model
send two commands, which splits one user action into two Undo steps and leaves the domain with a rule only one caller
keeps.

**Edit Times for a done slot reuses the times form.** `timesForm(ofBlock:)` also searches `planDone` by block ID. For
a completed task's block `applyTimes(toBlock:)` runs `updateBlock` as it does for any block (the estimate is left
alone). The split option is hidden: a finished block cannot be split.

**Add Another Block** is shown when the existing `canAddAnotherBlock(of:)` is true (steps or series) and the task is
open. The domain already refuses a block for a task that is not open, so this is a menu rule only.

## Risks / Trade-offs

- A moved finished block may overlap another done block or an open one → the times sheet already colours the band red
  on overlap and the others make room (`keepPushed`); done blocks are not pushed, so a clash with one stays visible.
- A done task now in Today's list could appear twice, as a leftover or candidate → it cannot, since a completed task is
  in neither; a test covers a task with a ticked block and another open block that day.
- Editing a standalone completed task's block changes its length with no estimate change → intended; the spec says the
  estimate stays.

## Open Questions

- The history entry's length for a ticked block follows the block; there is no separate "logged time" to keep apart.
  If the user wants the two to differ, that is a new feature.
