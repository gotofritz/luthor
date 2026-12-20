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

**3. What a block tick does.** Always Done for now: the block and its entry; for a task with a repeat rule the tick also
finishes the occurrence that block is for, so the due date moves on by the rule. Occurrences are tied to a time, not a
day: a task can have several in one day, each with its own entry, and each block ticked is one. This reverses #309, where
a block tick moved no date. The block menu keeps Finished as "tick,
then Task finished". The default outcome that was Finished for the last open step goes, as the user decided in #305
that completion is not offered when the last step is ticked.

**4. Finishing drops the entries not ticked, in every multiple task (confirmed).** Until now only Steps did, and a Series left them.
A "New instance" made for a block that never happened would otherwise stay on the history of a finished task. Alternative:
only for a task with no repeat rule. Rejected as one more difference to remember.

**5. The review's ended blocks (confirmed).** A block of a task in multiple mode is ticked with its entry, as a tick on the grid does;
for a task with a repeat rule, each block confirmed finishes the occurrence it is for, as a tick on the grid does, so
several in one day are fine. Today a Series logs an occurrence, which also ticks every block of the day and unplans the task; applying
that to a former Steps task would tick blocks the user did not confirm.

**6. Splitting.** Any task that has no repeat rule can be split: a standalone task, and a task already in multiple mode,
which gets one new entry after the block's entry. This widens what a Series with no rule could do, which was nothing.

**7. Text of a new entry.** "New entry" for both. Entries already written keep their text.

**8. Adding a block after one is ticked.** Ticking a block never closes the day for its task. A task in multiple mode
offers Add Another Block on a ticked block: the new block is for the first entry not ticked that has no block, else for a
new "New entry", and it goes in the first gap after the task's latest block (after now on today). A standalone task has
one *open* block, and a ticked one is history, so it offers Add Another Block too once it has no open block (today the
menu hides it for every standalone task, though the command allows it). The row tick is different: it finishes the day's
occurrence, ticks the task's blocks of the day and plans the task for no day, so another block that day starts from
Planned for or a drag onto the Hour grid.

**9. Names in the specs.** The deltas change the text and keep every scenario name (the validator does not allow dropping
one in a MODIFIED requirement), so a few scenario names still say "step" or "series". Rewording the requirements
and the user-facing words is the point of this change; the scenario names and the folder name follow in one mechanical
commit after it is archived.

## Risks / Trade-offs

- [A former Steps task changes behaviour: the row tick logs an occurrence, the last block no longer finishes it] →
  the proposal says so (BREAKING), Task finished is one click away, and the Entries list and the guide say it.
- [Mixing the stored words in one log: a task set to `steps` on one Mac and `series` on another] → both mean `multiple`, so
  there is nothing to merge.
- [A Mac on an older build skips `multiple`] → by the project's own rule nothing is done for older builds.
- [The tick on the row of a plain, ad hoc multiple task logs "Done" occurrences with no length, a bit odd for "write the
  novel"] → the entry takes the block's times when there is one; a per-entry text and the Entries list let it be edited.

## Migration Plan

None for the log. No script, no backup beyond the automatic ones. The snapshot cache is rebuilt: `StateSnapshotFile.revision`
is raised because `TaskMode` is in the state.

## Open Questions

1. **What an occurrence finished before the next one is due does to the due date.** Today the rule counts "after the
   previous due date and after today": a task due Tuesday, finished on Sunday, is next due the Tuesday after. The use case
   is a task finished at noon (next occurrence Tuesday), with a block added for more research the same afternoon: its tick
   is another occurrence, and the next one should still be Tuesday. Recommendation: an occurrence moves the due date only
   if the due date is today or earlier, so one finished while the next is still ahead leaves it. Alternative: count from
   today (the first date of the rule after today) whenever the due date is in the future, which gives Tuesday here but
   moves a task due in two weeks to Tuesday. Touches `repeating-tasks`' "Counted from the due date", so it is settled
   before `series-planned-date` is rewritten.
