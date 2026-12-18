# Design

## Context

See proposal.md for why. What stands today:

- `DoneBlockView` (`App/Luthor/DoneViews.swift`) has no tap handler; planned blocks set `library.selection`.
- The card shown is `selectedTask`, found in `tasks`, the list `presentTasks` builds. For Today that is carry-over,
  plan entries, candidates and waiting tasks. `plan.done` is not in it, so the selection of a finished block finds
  nothing, and `presentCompletion` does not mark such a task completed (no Reopen line on the card).
- `timesForm(ofBlock:)` and `timesForm(ofTask:)` look only at `planSlots` and `planBlocks`.
- A drag is a block payload dropped on the grid (`DayDropDelegate`), previewed by `previewBlock` and kept by
  `moveBlock`, both through `block(_:movedTo:)`, which refuses a ticked block (`!block.isDone`). `DayPlan.layout`
  treats ticked blocks and done tasks as fixed: they are laid first, and everything else goes round them. A done
  task's slot comes from `plan.done`, not from the plan's entries, so the layout cannot find the entry of a dragged
  block of a completed task.
- `Commands.updateBlock` writes a `BlockSet` and leaves the entry the block is for alone. `tickBlock` is what copies
  day, start and length into the entry, so an edited ticked block and its entry would disagree.
- A completed task's place on the day is its blocks on it (a completion pins the task's start, which `setStart` makes a
  block); an old log may hold a start with no block.

## Goals / Non-Goals

**Goals:**
- A finished block behaves like a planned one for clicking, Edit Times and, where allowed, Add Another Block.
- The entry log (History, Steps) stays true after a ticked block's times change.

**Non-Goals:**
- Changing a completed task's completion day, or any event.
- Dragging to another day: a drag stays on the day shown, as for a planned block.
- A done slot with a start and no block (old logs): it has no block, so no Edit Times and no drag; it can be
  selected like the others.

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

**A finished block drags through the same path as Edit Times.** A drop on the grid calls `moveBlock`, which calls
`updateBlock`, so the entry follows the block (see above) and one Undo takes both; `block(_:movedTo:)` no longer
refuses a ticked block. The pure layout is told which block is moving: `DayPlan.layout(movingBlock:)` takes that block
out of the fixed ones (`locked` and the ticked blocks) and lays it first at the drop minute, past what is still fixed,
so it cannot land on another finished block or an imported event, and the open blocks go round it as they do for a
planned one. For a block of a completed task the layout finds its slot in `done` rather than in the entries.
Alternative: keep finished blocks fixed and offer Edit Times only. Rejected: the user finds it odd to change times by
typing but not by dragging.

**The view treats a finished block like a planned one for dragging.** `DoneBlockView` gets the same `onDrag` payload
and small label as a planned block, but only when it has a block ID; a start-only done slot has none.

**One way back for a finished block.** `undoFinished(_:block:)` reopens the task when it is completed and unticks the
block otherwise. The menu used to choose by whether the slot had a block ID, which every completed task with a block
has, so Reopen on it unticked the block and left the task completed.

**Add Another Block** is shown when the existing `canAddAnotherBlock(of:)` is true (steps or series) and the task is
open. The domain already refuses a block for a task that is not open, so this is a menu rule only.

## Risks / Trade-offs

- A finished block is now moved by a stray drag → Undo takes the move and the entry change back in one step, and the
  drag tip shows where it would land.
- The layout change touches what every drag relies on → the existing layout tests for ticked blocks and done tasks
  stay as they are (nothing moves while nothing is dragged); new ones cover the dragged finished block.
- A moved finished block may overlap another done block or an open one → the times sheet already colours the band red
  on overlap and the others make room (`keepPushed`); done blocks are not pushed, so a clash with one stays visible.
- A done task now in Today's list could appear twice, as a leftover or candidate → it cannot, since a completed task is
  in neither; a test covers a task with a ticked block and another open block that day.
- Editing a standalone completed task's block changes its length with no estimate change → intended; the spec says the
  estimate stays.

## Open Questions

- The history entry's length for a ticked block follows the block; there is no separate "logged time" to keep apart.
  If the user wants the two to differ, that is a new feature.
