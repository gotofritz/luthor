# Proposal

## Why

Steps ("write the novel": one job done a bit at a time) and Series ("do yoga": the same job done whole, again and
again) were meant to tell two kinds of long task apart. In the data they are the same thing: a task with a list of
entries, each optionally given a block and a tick. Since [#305](https://github.com/gotofritz/luthor/issues/305) the
only thing that ends either is the explicit Task finished, so the differences left are small and mostly confusing:
the tick on a candidate row completes a Steps task but only logs an occurrence of a Series, a Steps task offers Done
for now and Finished while a Series does not, a Series cannot be split, and giving a Steps task a repeat turns it into
a Series behind the user's back. Two modes also make the new rules in `series-planned-date` twice as long. The user's
view is that the difference "is more trouble than it's worth".

## What Changes

- Two modes instead of three: **standalone** (done once) and **multiple** (done in parts, or many times, with a list of
  entries). Steps and Series both become multiple. Whether a task repeats is a separate matter, its repeat rule: a multiple
  task with no rule is ad hoc, one with a rule repeats.
- A task with a repeat rule is a multiple task, as a repeating series is today. Giving a multiple task a repeat no
  longer changes its mode.
- What a Series does becomes what every multiple task does: the tick on a candidate row logs an occurrence (the square
  tick, "Done this time") and leaves the task open; only Task finished completes it.
- What a Steps task did and a Series did not becomes what every multiple task does: Done for now and Finished in a block's
  menu, Split into entries, and dropping the entries not ticked when the task is finished.
- **BREAKING** (to behaviour): a task that was in steps mode no longer completes when its candidate row is ticked, and
  ticking the block of its last open step no longer finishes it. A task that was a series with no repeat rule can now be
  split. Ticking a block of a repeating task finishes an occurrence and moves its due date (#309 moved none), and a task
  can have several occurrences in one day.
- A block and its entry are two views of one thing: the tick, the day and the start of one are the other's.
- A task with a repeat rule always holds its next occurrence as an unticked, dated entry with no block, and its due date is
  that entry's date. Adding a block takes the entry, moving the block moves it, and finishing it makes the next one from
  the rule. An occurrence belongs to a time, so a task can have several in a day.
- A new entry made for a block is called "New entry", not "New Step" or "New instance". Existing entries keep their text.
- The UI says Multiple wherever it said Steps or Series as a mode: the mode picker, the bulk card, the Mode filter and the
  menus. "Make Series (No Schedule)" becomes a choice of Multiple in the mode picker.
- No change to the event format: `steps` and `series` keep replaying, as multiple (see design).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `entries-and-steps`: there are two modes; the tick of a block is always Done for now; Task finished and Finished drop
  the entries not ticked in every multiple task; splitting applies to any multiple task without a repeat rule.
- `repeating-tasks`: the next occurrence is an entry, and the due date is its date; a task that repeats is in multiple mode and giving it a repeat keeps it so; the requirements that
  say "series" say "task in multiple mode". "Finishing and the day's plan" and "Skipping an occurrence" are reworded by
  `series-planned-date`, which also changes what they do, so they are not touched here.
- `daily-review`: the ended-blocks outcome and the done list speak of multiple tasks.
- `day-calendar`: the finished-block requirements speak of multiple tasks, and Add Another Block is offered on a ticked
  block of any open multiple task and of an open standalone task with no open block.
- `blocks`: the estimate resizes the open blocks of any multiple task.
- `bulk-edit`: setting the standalone mode stops a repeat; there is no other mode to do it.
- `search-and-filter`: the Mode filter has two modes.
- `undo-redo`: the finished-occurrence scenario speaks of a multiple task.

## Impact

- Domain: `TaskMode` (two cases, `steps` and `series` read as `multiple`), `LibraryState.mode(of:)`, `isSeries`,
  `Commands.complete`/`finish`/`dropOpenSteps`, `Commands+StepBlocks` (`defaultOutcome`, `completeBlock`,
  `confirmBlock`), `Commands+Split`, `Commands+Repeat`, `Commands+Entries.setMode`, `Commands+Blocks` (the text of a new
  entry), `BulkEdit`, `LibraryExport` and `LibraryText` (the `mode` key reads all three words and writes `multiple`).
- View models and app: `LibraryViewModel` (`tickBlock`, `complete`, `finishesTask`), `+Entries`, `+Running`, `+Filter`,
  and the views for the mode picker, the entries list, the tick of a row and of a block, the Mode filter and the bulk card.
- A one-off migration script that appends the next-occurrence entry to every repeating task of the existing log (backup
  first), deleted once run.
- Tests: the Steps and Series flows merge; the golden log gets a line that sets `multiple`, and `golden-state.yaml`
  says `multiple` where it said `steps` or `series`.
- Docs: `docs/guide.md` ("Cards", "Repeating tasks", the steps and series sections), `docs/event-reference.md`
  (`TaskModeSet`), `docs/ui-reference.md`, `README.md`, the AGENTS.md code map.
- `series-planned-date` is rewritten against this change once it is accepted, and its Steps cases go.
