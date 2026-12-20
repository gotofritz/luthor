## Why

A task with a repeat rule should always say when its next occurrence is. Today, finishing an occurrence plans the task
for no day, so the user has to plan the next one by hand. This is the behaviour the user expects, from
[#319](https://github.com/gotofritz/luthor/issues/319), written as a spec first because it reverses what `docs/guide.md`
says ("Nothing is planned by itself").

It builds on `merge-steps-into-multiple`, which has two task modes (standalone and multiple), makes the next occurrence
of a repeating task an unticked, dated entry, and makes the due date that entry's date. Apply that change first.

## What Changes

There are two dimensions: the mode (standalone or multiple) and whether the task repeats (it has a repeat rule) or is
ad hoc (it has none). What follows is about a task in multiple mode **with a repeat rule**; an ad hoc multiple task keeps
today's behaviour.

- A multiple task with a repeat rule always has a planned date, and it is the date of its next unticked entry, which is
  its due date.
- Finishing an occurrence of such a task plans it for the next occurrence instead of for no day.
- Taking the planned date off such a task also takes its recurring date off: the next entry keeps no date and the rule
  stays, so the task is a candidate by its rule again.
- Skipping an occurrence of such a task moves the next entry to the date after, and plans the task for it.
- Converting a standalone task to multiple keeps what the standalone task was as the first entry of its History.
- A finished occurrence ticks the block that is its own (the first block of the day not ticked), not every block of the day.
- **BREAKING** (to the behaviour in `docs/guide.md`, "A task that repeats is a series"): a ticked multiple task with a
  repeat rule is no longer planned for no day.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `repeating-tasks`: MODIFIES "Finishing and the day's plan" (a repeating task is planned for its next occurrence, not
  for no day, and only its own block is ticked) and "Skipping an occurrence"; ADDS "A repeating task is planned" and
  "Converting to multiple keeps the task as its first entry".

## Impact

- `Commands+Series.swift` (`moveOn`, which today unschedules a task planned for that day or an earlier one),
  `Commands+Repeat.swift`, `Commands+Entries.swift` (setting the mode), and the view model that ticks a task.
- `docs/guide.md` ("Repeating tasks"), `docs/event-reference.md` ("Repeating tasks": the `TaskUnscheduled` it writes).
- No new event type and no new field: `TaskScheduled` and `EntrySet` already carry it.
- The repro in #319 (a standalone task converted to a series, repeat set, planned for today, ticked) left Planned for and
  History untouched. Finding why is a bug to fix against this spec, with a failing test first.
