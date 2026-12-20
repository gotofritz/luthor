# Design

## Context

`TaskMode` has three cases, `standalone`, `steps` and `series`, written by `TaskModeSet`. `mode(of:)` already reads a
standalone task with a repeat rule as a series, and giving a Steps task a repeat sets `series`. The code that treats the
two differently is short and listed in the proposal's Impact. See proposal.md for why.

## Goals / Non-Goals

**Goals:**
- One mode for "a task with entries", with the behaviour a Series has today wherever a Series and a Steps task
  differed, except that Steps's Done for now / Finished / split / dropping open entries apply to all.
- Every existing log replays to the same state as before, apart from the name of the mode.

**Non-Goals:**
- Renaming the `entries-and-steps` capability folder or the scenarios that still say "step" or "series" (the
  validator keeps scenario names across a MODIFIED requirement; a rename is a mechanical follow-up with the trait names).
- Planning a repeating task for its next occurrence: that is `series-planned-date`.
- An "hour" choice in the repeat menu. Occurrences belong to a time and a task can have several in a day already; a rule
  finer than a day is a future improvement, not worth the extra testing for now.
- Auto-completing a task when its last entry is ticked, and any other change to Task finished.

## Decisions

**1. The wire value.** `TaskModeSet` writes `multiple`. `steps` and `series` stay readable for ever and both mean
`multiple`; the log is never rewritten, and no event type or field changes. Alternative: keep writing `steps` and
`series` and let the reducer treat them as one. Rejected because the log would keep two words for one thing and
the next reader would have to know. The frozen-format checks (`frozen-event-fields.txt`, the golden log) hold: no field
changes, the golden log keeps lines with `steps` and `series` and gains one with `multiple`, and `golden-state.yaml`
and the YAML export write `multiple` (importing still accepts all three words).

**2. What the tick of a candidate row does.** For a task in multiple mode it logs an occurrence and leaves the task open
(what `complete` does for a Series now). A Steps task's row used to complete it; Task finished does that now. The row's tick
is the square for every task in multiple mode, as #305 made it for a Series.

**3. One thing, two views.** A block and its entry are the same information shown twice, on the Hour grid and in the
Entries list: the tick, the day and the start of one are the other's. The same holds for the next occurrence of a
repeating task, which is an unticked entry with a date and no block; adding a block gives it a place on the grid, moving
it moves the entry, and ticking it finishes the occurrence and makes the next entry from the rule counted from the day it
was done. So the use case of an extra block after the day's occurrence needs no special rule: the block takes the Tuesday
entry, the due date becomes today, and finishing it makes the next one for Tuesday. A day is not a unit the rules depend
on. The due date stays a `TaskDueSet` that is written with the entry's date (no new event); a repeating task of the existing log, which has a due
date and no such entry yet, gets its entry from a one-off migration (see Migration Plan), so no code has to handle a
repeating task without one.

**4. What a block tick does.** Always Done for now: the block and its entry; for a task with a repeat rule the tick also
finishes the occurrence that block is for, so the due date moves on by the rule. Occurrences are tied to a time, not a
day: a task can have several in one day, each with its own entry, and each block ticked is one. This reverses #309, where
a block tick moved no date. The block menu keeps Finished as "tick,
then Task finished". The default outcome that was Finished for the last open step goes, as the user decided in #305
that completion is not offered when the last step is ticked.

**5. Finishing drops the entries not ticked, in every multiple task (confirmed).** Until now only Steps did, and a Series left them.
A dash made for a block that never happened would otherwise stay on the history of a finished task. Alternative:
only for a task with no repeat rule. Rejected as one more difference to remember.

**6. The review's ended blocks (confirmed).** A block of a task in multiple mode is ticked with its entry, as a tick on the grid does;
for a task with a repeat rule, each block confirmed finishes the occurrence it is for, as a tick on the grid does, so
several in one day are fine. Today a Series logs an occurrence, which also ticks every block of the day and unplans the task; applying
that to a former Steps task would tick blocks the user did not confirm.

**7. Splitting.** Any task that has no repeat rule can be split: a standalone task, and a task already in multiple mode,
which gets one new entry after the block's entry. This widens what a Series with no rule could do, which was nothing.

**8. Text of a new entry.** Unchanged: a dash, for steps and series alike (the one `Commands+Blocks` already writes).

**9. Adding a block after one is ticked.** Ticking a block never closes the day for its task. A task in multiple mode
offers Add Another Block on a ticked block: the new block is for the first entry not ticked that has no block, else for a
new dash entry, and it goes in the first gap after the task's latest block (after now on today). A standalone task has
one *open* block, and a ticked one is history, so it offers Add Another Block too once it has no open block (today the
menu hides it for every standalone task, though the command allows it). The row tick is different: it finishes the day's
occurrence, ticks the task's blocks of the day and plans the task for no day, so another block that day starts from
Planned for or a drag onto the Hour grid.

**10. Names in the specs.** The deltas change the text and keep every scenario name (the validator does not allow dropping
one in a MODIFIED requirement), so a few scenario names still say "step" or "series". Rewording the requirements
and the user-facing words is the point of this change; the scenario names and the folder name follow in one mechanical
commit after it is archived.

## Risks / Trade-offs

- [A former Steps task changes behaviour: the row tick logs an occurrence, the last block no longer finishes it] →
  the proposal says so (BREAKING), Task finished is one click away, and the Entries list and the guide say it.
- [Mixing the stored words in one log: a task set to `steps` on one Mac and `series` on another] → both mean `multiple`, so
  there is nothing to merge.
- [The migration appends events to the real log] → a tested backup first, nothing written on a second run, and the script
  is deleted once the user has run it (as `migrate-view-to-context.sh` was).
- [A Mac on an older build skips `multiple`] → by the project's own rule nothing is done for older builds.
- [The tick on the row of a plain, ad hoc multiple task logs "Done" occurrences with no length, a bit odd for "write the
  novel"] → the entry takes the block's times when there is one; a per-entry text and the Entries list let it be edited.

## Migration Plan

The event format does not change, so no rewrite of the log: `steps` and `series` are read as `multiple` and stay in the
file. One one-off script, thrown away after the user has run it, **appends** to the log what the new model expects: for
every open task with a repeat rule and a due date that holds no unticked dated entry, the same unticked entry, dated
by the due date and with no block, that setting a repeat now makes. It reads the log with the real reducer and writes
through the real command, so it cannot disagree with the app; it backs the log up first (a tested backup), writes
nothing when run again, and prints the tasks it touched. Because the user is the only user, the app has no code for a
repeating task without its next entry. The snapshot cache is rebuilt: `StateSnapshotFile.revision` is raised because
`TaskMode` is in the state.

## Open Questions

None.
