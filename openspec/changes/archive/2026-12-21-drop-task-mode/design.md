# Design

## Context

`TaskItem.mode` is `standalone` or `multiple`, written by `TaskModeSet`. `LibraryState.mode(of:)` also reads a task with a
repeat rule as multiple. About 25 places branch on it (see Impact in proposal.md): completing, ticking a block, adding
a block (one open block for a standalone task, a dash entry for a multiple one), resizing blocks, placing a task on a
day, the review's done list, the card, the filter, bulk edit and the export. Four features convert a task to multiple
behind the user's back (Split, Add Another Block on a done task, a repeat, and since #328 Wait for…). What the mode
says is already in the task: a repeat rule says it repeats, and entries say it has a log. See proposal.md - Why.

## Goals / Non-Goals

**Goals:**
- Delete the mode and every branch on it, leaving two facts to branch on: the repeat rule, and (for the card) whether
  the task has entries.
- Keep every old log replaying, with no migration and no format change.
- One tick for a task, one tick for a block, each meaning one thing.

**Non-Goals:**
- A no-schedule repeat rule, and any change to how a repeat rule counts dates.
- Renaming scenarios that still say "standalone", "series", "steps" or "multiple". The delta specs keep those names
  (the validator refuses to drop or rename a scenario inside a MODIFIED requirement) and the tests carry them; one
  mechanical commit renames them with their traits once the change is archived, as #326 did.
- Auto-completing a task when its last entry or block is ticked (#305 chose against it, and this change agrees).
- Changing how projects complete or repeat.

## Decisions

**1. No stored mode; `TaskModeSet` replays as ignored.** The event type, its payload and its registry row stay, since
the event format is frozen and old logs must replay. The reducer applies nothing for it, as for `DayCapacitySet`
("no longer written or read"): `TaskItem.mode` goes, and with it `mode(of:)`, `storedMode(of:)`, `isMultiple`,
`setMode` and the inverse in `Undo+Structure`. `isBeyondExport` keeps listing it, so a compaction treats an old
`TaskModeSet` as an event it need not carry over. The golden log keeps its lines and `golden-state.yaml` loses its
`mode:` lines. *Alternative: keep a stored mode and set it automatically.* Rejected: two states remain, and every
rule keeps its branch.

**2. The tick of a task completes it; for a task with a repeat rule it finishes the occurrence.** `Commands.complete`
loses its `isMultiple` branch and keeps its `repeatRule` one: with a rule it is `finishOccurrence` (unchanged), without
one it is `finish`, which now drops the entries not ticked for every task. Task finished stays, for a task with a rule,
the only way to end it. One round shape for every row, with the tooltip told by the rule. *Alternative: choose the
shape from the entries.* Rejected: a rule the user cannot see.

**3. A tick on a block logs the sitting, for every task.** `defaultOutcome(ofBlock:)` goes: the outcome is Done for now,
and Finished is picked from the block's menu (`completeBlock(_, as: .finished)`, unchanged). The review ticks ended
blocks as Done for now. The block's tick is the square box, so `BlockTickButton` loses its round variant and
`endsWithTaskFinished` goes. The user chose this over the alternative: a block
tick that finishes a task on its first sitting, was rejected because the outcome would depend on history.

**4. An entry is made when a block is ticked, not when it is added.** Today a multiple task's new block gets a dash
entry at once, and `removeBlock` takes it back. For every task that would put a "-" line in the Entries list of each
planned task. Instead a block takes the first free entry when there is one (as now), and is for no entry otherwise;
`tickBlockOnly` makes the ticked dash when it finds the block has none (the code `completeBlock` already has,
`tickedEntry`, moves into it). Ticking again unticks both and leaves the one entry. `stepForNewBlock` returns nil for no
free entry, and the take-back in `removeBlock` goes, except for the next entry of a task with a rule, which a block
takes as now. *Alternative: a dash for every block.* Rejected for the noise; it is also the more complex of the two.

**5. Log Done instead of a no-schedule repeat.** The standing job with no schedule ("do yoga") used to log with the square
tick. It now has Log Done, in the task's menu and on its card, which is `finishOccurrence` for a task with no rule: the
same entry and the same plan change, no new code path. *Alternative: a "no schedule" repeat rule, so the tick means
"this time" for it.* Rejected: it needs a new shape of rule in the frozen format, a rule with no date to count, and a
branch in every requirement of `repeating-tasks` that assumes a rule has a next date. The price is a menu item instead
of one click for the standing job, about a third of the user's multiple tasks by their own estimate.

**6. Blocks are the same for every task.** `addBlock` loses `.standaloneHasBlock`. `resizeBlocks` always keeps the
blocks sized by hand and the ticked ones, and the standalone branch (a block follows the estimate however it was
sized) goes. `setTimes` no longer writes the estimate from the times of a plain task: a block given another length is
sized by hand, as for any task. Placing a task on a day by dragging it onto the Hour grid moves its one open block when it
has exactly one open block on another day, and adds a block otherwise (today a standalone task moves it and a multiple
task adds one).

**7. Add Another Block is offered on any open task, and on a completed one.** `addBlockToCompleted` loses its stored
mode check and its `TaskModeSet`; it keeps making what was done an entry (unless the done block has one), reopening,
and adding the new entry and block in one step to undo. It stays refused for a task with a repeat rule. `canAddAnotherBlock`
loses the standalone clause.

**8. Split, Wait for… and Stop Waiting write entries and nothing else.** `splitIntoSteps` and `delegate`/`reclaim` stop
writing `TaskModeSet`. Splitting is allowed for any open task with no repeat rule. #328's requirement that Wait makes
a task multiple is rewritten by the `day-planning` delta; its entries stay.

**9. The review.** `dayReview` lists an open task with an entry ticked that day as done, whatever the task. That includes a
task waiting for someone (its "waiting for" entry is ticked), which #328 already accepted as a trade-off.

**10. The card.** The Mode picker, "Make Multiple"/"Stop Being Multiple", the Mode filter and the bulk Mode field go. The
Entries section shows on every open task, since blocks, Log Done and Wait for… write to it and a plain task no
longer needs a mode to start one; Task Finished sits beside its heading for a task with a repeat rule only, since for
any other the tick does it. Log Done is a button there too.

**10a. The estimate sits under the entries.** The estimate means the length each block starts with: the day plan lays a
task with no block out at that length, a new block takes it and `resizeBlocks` keeps the open blocks to it unless sized by
hand. So on a task's card it moves from among the fields to directly under the Entries list (or its heading while empty), with a
label that says so ("Each block", the slider and its cross unchanged). A project's estimate is its own or a sum, so its card
is as it was. No event or reducer change.

**11. Export and the snapshot.** `LibraryExport` stops writing `mode`; `LibraryText` reads a `mode` key and drops it,
so an older export still imports. The format version does not change, because nothing a reader needs is added or
removed from what it must understand. `StateSnapshotFile.revision` goes up because `TaskItem` changes shape.

**12. Scheduling from an entry's date.** One command, `Commands.scheduleFromEntry(taskID:entryID:on:)`, writes the entry
with that date (`updateEntry`, which already keeps a repeating task's due date in step) and plans the task through
`moveToDay`, so open blocks come along and a task already on that day writes nothing for the plan. It is one
step to undo because both go in one `perform`. A task has one planned day, so with several dated entries the last
clicked wins. "Future" in the request is read as "not ticked and no block": an entry with a block is already placed on
the grid, and a ticked one is history. In the row, the line splits in two: the detail (date, start, minutes) is a
control or plain text by the rule above, and the text is the part that goes into editing, so the field replaces the
text and not the detail. *Alternative: schedule only the first dated entry.* Rejected as arbitrary.

**13. Planned for leaves the card; the plan is also an entry, kept in step.** This is a stepping stone to deriving the plan from
entries alone. The stored planned day (`TaskScheduled` and the plan's readers: Today, its manual order, leftovers, the
review, the calendar) is unchanged in this change. Added beside it is one function, `syncPlanEntry(of:)`, run at the end of
every command that changes a planned day (`schedule`, `unschedule`, `plan`, `moveToDay`, `delegate`, `reclaim`, the block
commands that plan a task, the review's defer), which makes the earliest unticked entry with no block carry the planned
day: it gives the day to that entry, or makes a dash dated that day, or on unplanning removes a dash made for it and
clears the date of any other. For a task with a repeat rule it does nothing, since its next entry already is the plan
(`planForNextEntry`, `syncDue`). The other direction is `scheduleFromEntry` (decision 12), which plans the task whenever
the date of that entry changes. The card loses its Planned for row and its picker; Today, the calendar and the menus
plan as before. *Alternative: derive the plan from the entries in this change.* Rejected by size: it rewrites
Today, the review, leftovers and the calendar at once. The follow-up deletes `TaskScheduled`'s readers and
`syncPlanEntry`'s second half.

**14. Start date goes.** `TaskDeferUntilSet` replays as ignored (as `DayCapacitySet`), `deferUntil(of:)`, the
effective-start walk through a project and the candidate rule disappear, and the card loses its Start row. A task that was held
back is a candidate; one that should wait is planned for the day it should come back. The text export reads a start
date and drops it.

**15. Due date is called Deadline.** The UI, the guide and the user-facing text of the specs say Deadline. The event
(`TaskDueSet`), the state and the code keep `due`: renaming them is not worth a format change. For a task with a repeat rule the
date is still the next entry's date, so splitting the user's plan from the external deadline for repeats is left to the
follow-up.

## Risks / Trade-offs

- [A one-off task with one block now needs a second action, because the block tick no longer completes it, and it
  carries over as a leftover until completed] → Finished is one right-click on every block, the row tick completes at once,
  and the review could offer Finished beside each ended block as a follow-up. This is the main cost, and the user accepted it.
- [Your multiple tasks with no repeat rule now complete on the row tick, which used to log a time] → Reopen and Undo
  bring a task back, its entries and blocks are kept, and Log Done is the old tick for a standing job. The guide says so.
- [A standing job has no one-click log] → Log Done, with a shortcut if it proves too slow; revisit a no-schedule rule
  only if a menu item is not enough.
- [The plan and its entry can disagree, if a path forgets to run `syncPlanEntry`] → a test that replays every planning
  command and checks the invariant, and the follow-up removes the second source.
- [An old `TaskModeSet` appears in an old log, so a reader might expect a mode] → no reader does: the reducer ignores it,
  the test for it is the golden log, which must still replay to `golden-state.yaml`.
- [Mixed builds] → by the project's rule nothing is done for older builds: an older build would still read the mode and
  show its pickers.
- [The scenario names that still say "series" or "standalone" mislead] → the rename follow-up, listed in tasks.md.

## Migration Plan

The log is not rewritten. `TaskModeSet` and `TaskDeferUntilSet` lines stay and are ignored, a task that was multiple is a
task with its entries, and the snapshot cache is rebuilt on first start. One one-off script, thrown away after the user has
run it (as `migrate-view-to-context.sh` was), **appends** the plan entries: for every open task planned for a day that has
no unticked entry with no block carrying that day, the same dash `syncPlanEntry` makes. It reads the log with the real
reducer and writes through the real command, backs the log up first (a tested backup), writes nothing when run again and
prints the tasks it touched. Rollback is a revert of the code; the appended entries are plain entries an older build
shows as such. The guide says what changes for a task that was multiple.

## Open Questions

- Whether the Entries section of a task with no entries shows an empty heading and an add field, or hides until the first
  entry and offers "Add Entry" in the menu. A layout choice, to be settled on the card's screenshot when it is built.
