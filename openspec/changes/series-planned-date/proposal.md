## Why

A series (a task with a repeat rule, or in steps mode with a recurring date) should always say when its next
occurrence is. Today, finishing an occurrence plans the task for no day, so the user has to plan the next one by hand.
This is the behaviour the user expects, from [#319](https://github.com/gotofritz/luthor/issues/319), written as a spec
first because it reverses what `docs/guide.md` says ("Nothing is planned by itself").

This change is a **draft for the user to decide**: it records the expectations as requirements. Nothing is built.

## What Changes

- A series with a recurring date always has a planned date, and it is the date of the next iteration.
- Finishing an occurrence plans the series for the next occurrence instead of for no day.
- Taking the planned date off also takes the recurring date off.
- Converting a standalone task to a series or steps keeps what the standalone task was as the first entry of its History.
- **BREAKING** (to the behaviour in `docs/guide.md`, "A task that repeats is a series"): a ticked series is no longer
  planned for no day.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `repeating-tasks`: MODIFIES "Finishing and the day's plan" (a series is planned for its next occurrence, not for no
  day); ADDS "A series with a recurring date is planned" and "Converting to a series keeps the task as its first entry".

## Open questions

- "If the planned date is unticked, so is the recurring date": does the repeat rule stop, or only the due date go? The
  delta below assumes only the recurring (due) date goes and the rule stays, so the series is a candidate by its rule
  again; say if the rule should stop.
- "What was the standalone entry": a standalone task has no entry today. The delta below assumes a standalone task that
  is already ticked done, with its day, becomes the first ticked entry; one that is open adds none.
- Skip: does skipping plan the series for the next occurrence too? The delta below says yes.
- The repro in #319 (a standalone task converted to Series, repeat set, planned for today, ticked) left Planned for and
  History untouched, though `Commands.complete` already handles a series. Finding why is a bug to fix against this
  spec once it is decided, with a failing test first.

## Impact

- `Commands+Series.swift` (`moveOn`, which today unschedules a task planned for that day or an earlier one),
  `Commands+Repeat.swift`, `Commands+Entries.swift` (setting the mode), and the view model that ticks a series.
- `docs/guide.md` ("Repeating tasks"), `docs/event-reference.md` ("Repeating tasks": the `TaskUnscheduled` it writes).
- No new event type and no new field: `TaskScheduled` and `EntrySet` already carry it.
