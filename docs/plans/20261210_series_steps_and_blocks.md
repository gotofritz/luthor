# Series, steps and blocks

Status: decided 2026-12-10, slices 1 (blocks), 2 (entries and modes) and 3 (series) built, the others not started. Replaces the clone-based model behind
"ad hoc" (#177) and "split" (#186, #242). Tracking issue: #275.

## Problem

Ad hoc, repeat and split all make a **copy** of a task to stand for something
that is not a new task:

- finishing an ad hoc or repeating task leaves a finished twin behind and
  makes a new open one, so "write a blog post" shows up as many identical
  tasks in Projects, Today's lists and the reviews;
- splitting a task copies it into steps that share only a title and one link
  (`TaskSplitOff`), which nothing reads;
- the identity of the work is lost, so the app cannot say "done 7 times, about
  3h each" or "this job took two sittings", which is what the N of ALPEN
  (compare estimate with time spent) needs;
- "done" is unclear: ticking one of several clones should not tick the others,
  and on Today a block that has already ended is still open until ticked by hand;
- notes are used as a step list because subtasks are too much work to create.

Two different use cases were forced into one mechanism: a **series** (one
standing piece of work, done many times) and **steps** (one job in several
parts, done once). A third idea hides in split: a **block**, a stretch of
calendar time, is not the same thing as the task it is spent on.

## Decisions

Made with the user on 2026-12-10.

1. A task has an explicit **mode**: standalone, steps or series.
2. A task has one list of **entries**: one line of the list between Mode and
   Additional info (a step in steps mode, an occurrence in a series' history). An
   entry has text and, optionally, a tick, a day, a start time and the minutes
   spent. A ticked entry shows them as `2024-03-22 14:33 30m Talk to lawyer`. Today's notes become entries; a line with no
   metadata is plain info in any mode. The section is called "Additional info"
   for a standalone task and "Steps" or "History" in the other modes.
3. **Series** is one standing task. Finishing an occurrence appends an entry (the
   day and the minutes) and the task stays open: no clone, and views show one
   item. Ad hoc is a series with no schedule; a scheduled repeat is a series
   with a rule. One setting replaces the ad hoc flag, and ad hoc and repeat no
   longer exclude each other.
4. **Steps**: ticking a step ticks only that step. "Split task…" becomes "Split
   into steps".
5. A **block** is a stretch of a day (day, start, length) that points at a task,
   and when the task has steps, at one step, chosen when the block is
   scheduled. A task can have several blocks on one day, so Split needs no
   clone. Ticking a block writes an entry on its task. A block that points at
   no task is an **untracked block** (lunch, a meeting): the day's blocks of
   untracked time (`DayBlockSet`) are the same kind of thing and fold into
   blocks, so the calendar has one kind of block.
6. Ticking a block or step has two outcomes: **Done for now** (entry logged, task
   stays open) and **Finished** (entry logged, task completes). The default is
   Finished for a standalone task and Done for now for steps and series, except
   that ticking the last open step defaults to Finished.
7. **Today's review** pre-ticks blocks that have ended, with the default
   outcome; the user changes the exceptions. The log never says something was
   done that the user did not confirm, so nothing is completed silently when a
   block ends.
8. Entries are real events with their own IDs, not text parsed out of the notes
   string: two Macs adding an entry at once must both survive, and reviews sum
   minutes without parsing.
9. Old data is **migrated once**, with a script, not carried by the reducer for
   ever. It only appends events, after a backup. Finished clones of an ad hoc
   or repeating task become one series with an entry per completion; steps made
   by a split become steps of their first task; notes text becomes entries;
   `TaskTimeLogged` minutes become entries; blocks of untracked time become
   blocks with no task. The retired events are then
   removed from the registry and the reducer. This is a breaking change under
   the event-sourcing rules (backup, tested script, `!` commit, a new minor
   release while below 1.0). Slices before it are additive.
10. A **ticked entry** either comes from a block and has that block's day, start and
    length, or has no block and only the time it was ticked, with a duration of 0.
    The times are a snapshot copied onto the entry when it is ticked, not a live
    link to the block, so a time on an entry is always the one the block had.
    Unticking an entry clears its tick and times and leaves its block as it is
    (a ticked block is history; it is removed on that day's hour grid).
11. Scheduling a task that is not standalone picks the next unticked entry. A block
    made for such a task with no unticked entry creates one, named "New Step" in
    steps mode and "New instance" in a series. Finishing a steps task or a series
    with unticked entries drops them (removed; ticked ones stay; undo restores them).

## Slices

Each slice is a sub-issue of the tracking issue, with its acceptance tests
first, and is additive until the last one.

1. **Blocks** (#276): the day calendar holds blocks, separate from the
   task, several per task and day, each with its own start and length and a
   tick. A block with no task is an untracked block, so the existing blocks of
   untracked time become the same thing. Replaces one-block-per-task,
   `TaskStartSet` and the length derived from the estimate. First because series, steps and Today's ticking all need it.
2. **Entries and modes** (#277): the entry list, the mode flag, notes
   shown as "Additional info", entry events with undo, export (YAML) and Compact
   Log support.
3. **Series** (#278): finishing an occurrence logs an entry and keeps the
   task open; ad hoc as a series with no rule; the card shows the history; one
   row in every view. Needs 2.
4. **Steps** (#279): steps mode, a block attached to a step, Split into
   steps, Done for now and Finished, the last-step default. Needs 1 and 2.
5. **Today ticking and review** (#280): ended blocks pre-ticked in the
   review, exceptions carried over, the day's review counts entries and their
   minutes, estimate history read from entries. Needs 1 and 2.
6. **Migration and cleanup** (#281): the one-off script with a tested
   backup, removal of `TaskAdHocSet`, `TaskRecycled`, `TaskSplitOff`, `DayBlockSet`,
   `DayBlockRemoved`, the old session events and the clone code, golden log and frozen lists updated, docs
   (`guide.md`, `ui-reference.md`, `event-reference.md`, code map). Last.

## Open questions

- Settled in slice 6: the migration is a throwaway button, Settings → This Mac → Migrate Old Data, that backs the log up
  (`backups/migrate-<date>`, never pruned) and only appends, because it reads the old events. Finished copies of a
  repeating or ad hoc task (the open one at the end of the chain of `TaskRecurred` and `TaskRecycled` keeps its ID)
  become entries "Done" of that task, which becomes a series; a family of `TaskSplitOff` becomes a steps task (the
  first open one keeps its ID, one step per task with the task's title); their blocks move over and point at the
  entry; the copies are deleted; untracked `DayBlockSet` blocks are written again as `BlockSet`s. Not done: notes are
  not parsed into entries, and `TaskTimeLogged` stays, as the review still writes it for the minutes typed. Nothing
  writes `TaskSplitOff`, `TaskAdHocSet`, `TaskRecycled` or `DayBlockSet` any more. The types and their replay stay for
  now: the task at the end of a recycled chain exists only because `TaskRecycled` made it, so they can go only after
  the migration has run and Compact Log has rebuilt the log. Then one more change deletes them, the migration and its
  button, and their `frozen-event-*` lines, with a `!` commit.

- Settled in slice 5: the minutes of a day for a task are those of its ticked entries dated that day plus the minutes
  typed into the review (`TaskTimeLogged`), which now only holds what the entries do not: typing a day's total writes
  the difference, so the total is what was typed and never less than the entries hold. The estimate history adds the
  entries' minutes over all days. `TaskTimeLogged` is no longer needed for new data once a tick writes an entry; the
  migration turns old ones into entries with no block (derived IDs) and retires the event. The review lists the ended
  blocks not ticked (a day gone by: all; today: those over by now), pre-ticked with the default outcome; closing the
  review ticks the ones left ticked (a series block logs one occurrence), the unticked ones stay, are kept as exceptions
  in the window, and carry over as the task is still planned for that day. A steps task or series with an entry ticked
  that day is done for it in the review. Closing the review itself cannot be undone, the ticks can.

- Settled in slice 4: a steps task's estimate stays its own, the budget for the whole job; each block has its own
  length and each ticked step has the block's minutes, so the time spent on the steps is read from the entries and
  nothing is summed into the estimate. "Split task" is the tick inside Edit Times and is now "Split into steps": one
  task goes into steps mode with two steps and a block each (Step 1 and Step 2 for a task with no steps, else New
  Step after the step of the block), no clone; a deferred second step has no block. A series is not split. Ticking
  a block of a steps task ticks its step with the block's times (Done for now, or Finished, the default for the last
  open step); a block of a series is ticked by finishing an occurrence. Unticking a block leaves its step. The
  block label does not show the step yet.

- Settled in slice 3 (follow-up): entries gain an optional start time (`EntrySet.start`, minutes after midnight),
  so a ticked entry shows its day, start and minutes (decision 10). Finishing an occurrence copies the day, start
  and length of the task's block that day, else the time it was finished with 0 minutes. Picking the next entry,
  the default names and dropping on finish (decision 11) belong to slice 4.

- Settled in slice 3: a repeat rule or the old ad hoc flag on a standalone task reads as the series mode, until the
  migration clears them, so nothing has to be converted by hand; stopping the rule makes the task ordinary again,
  and picking another mode stops the rule. Finishing an occurrence writes an entry with the text "Done", the
  day, and the minutes if given; it ticks the task's blocks that day, which stay on the calendar as done, plans the
  task for no day (so it is a candidate again, and no leftover) and moves a rule's due date on. Skipping moves the
  due date and takes the task and its blocks off the day, with no entry. A repeating project is still copied, not a series. The day's review lists a series done on a
  day by its entry for it; the finer review of ticks and minutes stays with slice 5.

- Settled in slice 1: a task planned for a day with no block still gets an implicit stretch laid out from its
  estimate, until it is given a block (a drag, a start time, Edit Times, drawing). A block's length is its own: the
  estimate no longer resizes it. A block puts its task on its day whichever day the task is planned for, so a task
  can have blocks on several days. Planning a task for another day, or taking it off its day, removes its blocks on
  the day it leaves.
- What is a task's estimate in steps mode: its own, the sum of its steps', or
  both shown? Estimate against minutes spent is the review's question, so slice
  4 and 5 decide this together.
- Where `TaskTimeLogged` (minutes typed in the review) ends up: probably as
  entries with no block, decided in slice 5.
- Settled in slice 1: imported appointments stay their own events (identity from the source calendar, refreshed and
  removed by the import) and are drawn and laid out like any block, but are not blocks in the model; one matched to
  a task (#261) will be tickable once ticking writes entries (slice 5).
