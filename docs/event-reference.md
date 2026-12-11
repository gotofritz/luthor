# Event reference

What each event in the log means: its fields, which are optional, what replay does with it, and when replay
ignores it. The log's files and line format are in [`log-format.md`](log-format.md); the exact field names are
frozen in `Tests/LuthorStoreTests/Fixtures/frozen-event-fields.txt`, and one example line for every type is in
`golden-log.jsonl`.

**Keep this page current:** a change that adds an event type, or adds or changes a field of one, updates its
entry here in the same PR (see `AGENTS.md`). A test (`EventReferenceTests`) fails if a type in
`EventTypeRegistry` has no entry, if an entry has no table row for one of the type's fields, or if an entry
names a type that does not exist.

## Reading an entry

Every line also carries `id`, `device`, `lamport` and optionally `at` (see `log-format.md`); the tables list
only what is under `data`. Replay applies the events in order of `lamport`, then device, then event ID, and
each ID once.

- IDs (`taskID`, `contextID`, `tagID`, …) are strings. A task and a project are the same kind of item and share
  `TaskID`; an item with a `kind` is a project.
- Dates are text, `YYYY-MM-DD`. A time of day is a whole number of minutes after midnight.
- A field marked *optional* may be left out of the line, and a `null` reads the same as a missing field. Where
  the event uses an optional field to clear something, the entry says so. A field not marked optional is
  required: a line without it is damaged (reported with its file and line number, and left out of the state).
- A field that holds a closed list of values (`kind`, `priority`, a repeat `unit`, a weekday) is read strictly:
  a value this build does not know makes it skip the whole event, as for an unknown type, and leave the line in
  the log.
- *Ignored* means replay sets the event aside without changing the state and counts it by reason (Settings →
  This Mac). The reasons are `itemMissing`, `itemDropped`, `itemNotOpen`, `alreadyExists`, `contextMissing`,
  `tagMissing`, `invalidPlacement` and `unknownSetting`. An event that does nothing because there is nothing
  to do (clearing what is not set, say) is not counted. An entry that does not say when it is ignored is never
  ignored.
- An item is *open* until it is completed or dropped. Completing or dropping a project takes the open items
  filed in it, at any depth, along with it (they are reopened together with it).
- *Compact Log* rebuilds the log from the library. The events an entry says it carries over are kept as they
  are, because the library cannot hold what they record; the others are replaced by events that rebuild the
  same state.

## Items

### `TaskCaptured`

Makes an item: a task, or with `kind` a project. This is how every item begins.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the new item's ID |
| `title` | string | its title |
| `contextID` | string, optional | the context it belongs to; a log written before contexts existed has none, which reads as `default` |
| `createdOn` | date, optional | the day it was captured; shown on the card. Left out for an item captured before cards showed it |
| `parentID` | string, optional | the item it is filed in; none for a top-level item |
| `kind` | `parallel` or `sequential`, optional | makes the item a project that hands out its next actions that way; none for a task |

Ignored when an item with this ID was ever captured, even if it is completed, dropped or deleted
(`alreadyExists`), and when the context was deleted (`contextMissing`). A `parentID` that does not exist, is not
open or is in another context is not an error: the item is top-level. Filing an item under a task makes that
task a parallel project.

### `TaskCompleted`

Completes an open item, with the open items filed in it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `completedOn` | date, optional | the day it was done; none in a log written before the day was kept (see `CompletionDated`) |

The item leaves its parent's list and is kept as completed; its planned day and delegation are let go (the
planned day is remembered, so the day's review can list it as done and reopening puts it back). Its due date,
tags and repeat rule stay. Everything taken along gets the same `completedOn`. Completing a repeating project does
not make the next one: the app writes a `TaskRecurred` next to it. The app no longer completes a series this way:
finishing an occurrence writes an `EntrySet` (and moves the due date on) and the task stays open. Ignored when the
item does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `TaskReopened`

Brings back a completed or dropped item, with everything its completion or drop took along.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |

It goes back into its parent if that is still open and in its context, else it is top-level. A task goes back to
the day it was planned for when it was completed. Ignored when the item does not exist (`itemMissing`), is open,
or was taken along by another item's completion or drop and so cannot be reopened on its own (`itemNotOpen`).

### `CompletionDated`

Gives a completed item the day it was done on, for a completion written without one.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the completed item |
| `completedOn` | date | the day it was done |

Changes only that item, not those its completion took along. Ignored (`itemNotOpen`) unless the item exists and
is completed, whether or not it was taken along. Compact Log carries it over.

### `TaskRenamed`

Gives an item another title.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `title` | string | the new title |

Applies to an open or completed item. Ignored when the item does not exist (`itemMissing`) or is dropped
(`itemDropped`).

### `TaskNoted`

Sets an item's notes, plain text, or clears them.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `notes` | string, optional | the notes from now on; none clears them |

Applies and is ignored as `TaskRenamed` is.

### `TaskKindChanged`

Makes an item a project of a kind, or with no kind a task again.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `kind` | `parallel` or `sequential`, optional | the kind from now on; none makes it a task |

Ignored when the item does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `TaskModeSet`

Gives a task a mode: `standalone` (one piece of work, done once, the mode every task starts in), `steps` (one job in
several parts) or `series` (one standing piece of work, done many times). The mode says what the task's entries
mean; it changes none of them.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `mode` | `standalone`, `steps` or `series` | the mode from now on |

Ignored when the task does not exist (`itemMissing`) or is dropped (`itemDropped`). An event with a mode this build
does not know is skipped and left in the log. A copy of a task (Duplicate) has the mode of the original. The text
export holds it. Undo sets the mode it was. A standalone task that has a repeat rule (or the old ad hoc flag) is read
as a series, so the mode written is not always the mode shown: stopping the rule shows it standalone again.

### `EntrySet`

Adds an entry to a task's list, or changes the one with this ID: a line of text and, optionally, a tick, a day, a start
time and the minutes spent. A step is an entry with a tick, a line of history one with a day and minutes, plain information
one with none. The event says all of the entry: a tick, day, start or minutes left out are cleared. Each entry has an ID of
its own, so two Macs adding entries at once both keep theirs.

| Field | Type | Meaning |
|-------|------|---------|
| `entryID` | string | the entry |
| `taskID` | string | the task whose list it is on |
| `text` | string | what it says; not blank |
| `isDone` | bool, optional | ticked or not; none for an entry with no tick box |
| `date` | date, optional | the day it is about |
| `start` | int, optional | when it started, in minutes after midnight on its day (not below zero; a day that runs on past midnight counts past 1440). A ticked entry has its block's start, or the time it was ticked |
| `minutes` | int, optional | the minutes spent, not below zero. A ticked entry has its block's length, or 0 |
| `position` | int, optional | where a new entry goes in the list, counted from 0; none for last. An entry that is already on the list keeps its place |

Ignored when the task does not exist (`itemMissing`) or is dropped (`itemDropped`), and when the text is blank, the
minutes or the start are below zero (`invalidPlacement`). A completed task keeps its entries. A copy of a task has copies of its
entries with IDs worked out from the copy (`EntryID.copied`), and a copy made by a repeat has them unticked and with
no day, start or minutes. The text export holds them, in order. Undo puts the entry back as it was, or takes it off.

### `EntryRemoved`

Takes an entry off a task's list.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `entryID` | string | the entry |

Ignored when the task does not exist (`itemMissing`) or is dropped (`itemDropped`), and when it has no entry with
this ID (`itemMissing`). Undo puts the entry back in the place it had.

### `TaskMoved`

Files an open item in another item, at the end of that item's children, or makes it top-level.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item to move |
| `parentID` | string, optional | the item to file it in, which becomes a project if it was a task; none makes it top-level |

Ignored when the item does not exist (`itemMissing`) or is not open (`itemNotOpen`), and when the parent is not
open, is in another context or is inside the item's own subtree (`invalidPlacement`). Moving an item to where it
already is does nothing and is not counted.

### `TaskPrioritized`

Gives an item a priority, or clears it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `priority` | `A`, `B`, `C` or `someday`, optional | the priority from now on; none clears it |

Applies to an open or completed item. Ignored when the item does not exist (`itemMissing`) or is dropped
(`itemDropped`).

### `TaskEstimated`

Gives an item an estimate in minutes, or clears it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `minutes` | int, optional | the estimate from now on; none clears it |

Applies and is ignored as `TaskPrioritized` is. Replay keeps the estimate a task had when it was first planned
for a day, so a later change does not alter what the daily review counted it at.

### `TaskDropped`

Gives up an open item: it leaves every list without being completed, with the open items filed in it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |

Its planned day and delegation are let go. `TaskReopened` brings it back. Ignored when the item does not exist
(`itemMissing`) or is not open (`itemNotOpen`).

## Contexts and settings

A context is a separate set of tasks, projects and tags. The context `default` always exists, named `Default`.

### `ContextCreated`

Adds a context to the context switcher, after the others.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the new context's ID |
| `name` | string | its name |

Ignored when a context with this ID exists (`alreadyExists`).

### `ContextRenamed`

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `name` | string | its new name |

Ignored when the context does not exist (`contextMissing`).

### `ContextDeleted`

Takes a context away with everything in it: its items, tags, plan of days, blocks, imported calendar events,
logged time, reviewed days and setting overrides.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |

The events that made those things stay in the log; replay leaves them out, and a later `TaskCaptured` or
`SettingChanged` that names the context is ignored (`contextMissing`). Ignored when the context does not exist
(`contextMissing`), and for the only context there is (`invalidPlacement`).

### `TaskMovedToContext`

Takes an open item to another context, with the open items filed in it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `contextID` | string | the context it goes to |

The item leaves its parent and is top-level in the new context, so it shows in that context's inbox if it has no
priority or estimate. The planned day, delegation and tags of every item moved are let go, as planning and tags belong to
one context. Ignored when the item does not exist (`itemMissing`) or is not open (`itemNotOpen`), and when the
context does not exist (`contextMissing`).

### `SettingChanged`

Changes one setting for the whole library, or for one context.

| Field | Type | Meaning |
|-------|------|---------|
| `key` | string | the setting's name: `defaultEstimateMinutes`, `dayStart`, `defaultContextID`, `themeAccent`, `dayChangesAt`, `defaultProjectPriority`, `defaultProjectEstimateMinutes`, `tipsEnabled`, `tipDismissedOn` or `maxCalendarFutureMonths` |
| `value` | string, optional | the new value, as text (`themeAccent` is one of `navy`, `alpine`, `glacier`, `forest`, `plum`, `graphite`, `red`, `sunflower`; times are minutes; `tipDismissedOn` is a date); none clears it |
| `contextID` | string, optional | the context the value is an override for; none sets the global value |

The value in force is the context's override, else the global value, else the built-in default. Clearing an
override makes the global value apply again. A value its setting cannot read (text for a number, a time outside
the day) is kept but read as if there were none. Nothing reads `defaultContextID` any more. Ignored when the key is not one this build knows (`unknownSetting`; the line stays in the log), and
when the context was deleted (`contextMissing`).

## Planning

A task is planned for a day with `TaskScheduled`. Due dates and start dates never plan a task: they only rank
it, hold it back or show it.

### `TaskScheduled`

Plans an open task for a day. Scheduling it again moves it to the new day.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `date` | date | the day |

Moving the task to another day clears its start time. The first time a task is planned, replay remembers its
estimate as the one the daily review counts it at. Ignored when the item does not exist (`itemMissing`) or is
not open (`itemNotOpen`), and when the task is delegated, which has to be reclaimed first (`invalidPlacement`).

### `TaskUnscheduled`

Takes a task off the day it was planned for, and clears its start time.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |

### `DayPlanOrdered`

Sets the manual order of one context's plan for a day.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `date` | date | the day |
| `taskIDs` | list of strings | the tasks in the order chosen |

A task named twice stays at its first place; an empty list clears the order. Tasks planned for the day and not
named follow, and a task named that is not planned for the day is skipped when the plan is read. Replay does not
check the tasks or the context. Compact Log carries it over.

### `TaskStartSet`

Sets the time of day a planned task starts at, in place of following the tasks before it, or clears it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `date` | date | the day the start is for |
| `minute` | int, optional | minutes after midnight, 0 to 1799 (the day may run on past midnight); none, or a minute outside that, clears it |

It only holds while the task is planned for `date`. Ignored when it is not (`invalidPlacement`). Compact Log
carries it over.

### `DayBlockSet`

Puts a block of untracked time (a lunch, a shopping trip) on a context's day, or changes the block with this ID.
Tasks flow round it.

| Field | Type | Meaning |
|-------|------|---------|
| `blockID` | string | the block |
| `contextID` | string | the context |
| `date` | date | the day |
| `title` | string | what it is |
| `start` | int | minutes after midnight |
| `end` | int | minutes after midnight, up to 1800 |

Ignored unless the times make a stretch: `start` from 0, `end` after `start` and at most 1800
(`invalidPlacement`). Replay does not check the context. Compact Log carries it over.

### `DayBlockRemoved`

Takes a block off its day.

| Field | Type | Meaning |
|-------|------|---------|
| `blockID` | string | the block |

Compact Log carries it over.

### `BlockSet`

Puts a block on a context's day, or changes the block with this ID: a stretch of the day, with its own start and
length. A block with a `taskID` is time for that task and puts the task on the day; a task may have several
blocks on a day and blocks on several days, and a task with blocks stands in them instead of as one stretch as
long as its estimate. A block with no task is an untracked block (a lunch, a meeting) with its own title; tasks
flow round it. A block replaces the single start time of `TaskStartSet`, and the old `DayBlockSet` is the same
thing as an untracked `BlockSet`.

| Field | Type | Meaning |
|-------|------|---------|
| `blockID` | string | the block |
| `contextID` | string | the context |
| `date` | date | the day |
| `start` | int | minutes after midnight |
| `end` | int | minutes after midnight, up to 1800 |
| `taskID` | string, optional | the task the block is for; none for an untracked block |
| `title` | string, optional | what an untracked block is called; a block of a task shows the task's title |
| `entryID` | string, optional | the entry (a step or an occurrence) of the task the block is for; none for a block of a standalone task. The id need not name an entry that exists: a block whose entry is gone is for none |

Ignored unless the times make a stretch: `start` from 0, `end` after `start` and at most 1800
(`invalidPlacement`); when the context does not exist (`contextMissing`); and for a task that does not exist
(`itemMissing`) or is in another context (`invalidPlacement`). A task that is done or dropped keeps its blocks, and a
block may be set for one (a rebuilt log writes a task finished before its blocks). Setting a block again keeps whether it
is ticked. A block goes with its task when the task is deleted or taken to another context, and with its context.
Compact Log writes the blocks that stand (and which are ticked), not the events that set them.

### `BlockRemoved`

Takes a block, of a task or untracked, off its day.

| Field | Type | Meaning |
|-------|------|---------|
| `blockID` | string | the block |

Compact Log carries it over.

### `BlockTicked`

Ticks a block as done, or unticks it. A ticked block is locked in its place on the day: it does not move for what
is put on it, and the tasks go round it. A task's blocks stay where they were when the task is done.

| Field | Type | Meaning |
|-------|------|---------|
| `blockID` | string | the block |
| `isDone` | bool | ticked or not |

Ignored when no block has this ID (`itemMissing`). Compact Log carries it over.

### `TaskDelegated`

Hands an open task to someone else. It leaves its planned day and stays open.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `to` | string | who has it now |
| `since` | date | the day it was handed over |
| `followUpDate` | date, optional | the day it comes back to the candidates; none until it is reclaimed |

Delegating again replaces the delegation. A delegated task cannot be planned (see `TaskScheduled`). Ignored when
the item does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `TaskReclaimed`

Takes a delegated task back.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |

### `TaskDueSet`

Gives an item a due date, or clears it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `date` | date, optional | the due date; none clears it |
| `isHard` | bool | a hard deadline (`true`) or a target date (`false`); `false` when there is no date |
| `minute` | int, optional | the time of day it is due, 0 to 1439; none for a day with no time, read as 09:00. A `TaskDueSet` that sets a new date without a `minute` clears the time |

A hard deadline surfaces in Today's candidates once due, ahead of tasks of its priority; a target date is only
shown on the card and the calendar. A task with no due date of its own takes its nearest ancestor's for ranking.
A `minute` outside the day is dropped and the date stays. Applies to an open or completed item (completing
keeps the due date). Ignored when the item does not exist (`itemMissing`) or is dropped (`itemDropped`).

### `TaskDeferUntilSet`

Holds an item back until a start date, or clears it.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `date` | date, optional | the first day it may be planned; none clears it |

Until that day the task is no candidate for Today's plan; the tasks in a project held
back wait with it (the latest start date up the project tree counts). A task already planned for a day stays on
that plan. Applies and is ignored as `TaskDueSet` is.

### No longer written or read

The next four events stay known types so an old log opens and Repair Log does not take them for damage. Replay applies none of
them and does not count them as ignored.

### `DayCapacitySet`

Once set the minutes one context had on a day. Compact Log carries it over.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `date` | date | the day |
| `minutes` | int, optional | the capacity; none fell back to the weekday's |

### `DayHoursSet`

Once set the hours a context worked on a day. Compact Log carries it over.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `date` | date | the day |
| `start` | int, optional | the minute the day starts at |
| `end` | int, optional | the minute the day ends at |

### `TaskSessionSet`

Once set apart a stretch of a planned task's day. Splitting a task now makes a step, a task of its own
(`TaskSplitOff`).

| Field | Type | Meaning |
|-------|------|---------|
| `sessionID` | string | the session |
| `taskID` | string | the task |
| `date` | date | the day |
| `start` | int | minutes after midnight |
| `minutes` | int | its length |

### `TaskSessionRemoved`

| Field | Type | Meaning |
|-------|------|---------|
| `sessionID` | string | the session |

## Daily review

Logged time and reviewed days. None of these events checks the task or the context it names.

### `TaskTimeLogged`

Sets the minutes spent on a task on one day, as entered by hand. Logging again for the same task and day
replaces the minutes.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the task |
| `date` | date | the day |
| `minutes` | int, optional | the minutes; none, or zero or less, clears them |

Ignored (`itemMissing`) for a task that does not exist. Deleting the task (`TaskDeleted`, or deleting its context)
takes its logged time away. Compact Log carries it over.

### `UnplannedTimeLogged`

Sets the minutes a context spent on one day on work that was not in the plan. Logging again replaces the minutes.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `date` | date | the day |
| `minutes` | int, optional | the minutes; none, or zero or less, clears them |

Compact Log carries it over.

### `DayReviewed`

Closes the review of a context's day, with a one-line note. Reviewing the day again replaces the note.

| Field | Type | Meaning |
|-------|------|---------|
| `contextID` | string | the context |
| `date` | date | the day |
| `note` | string, optional | what the day taught; none for no note |

Compact Log carries it over.

## Tags

Tags belong to one context, so `@calls` at Work and at Home are different tags.

### `TagCreated`

| Field | Type | Meaning |
|-------|------|---------|
| `tagID` | string | the new tag's ID |
| `name` | string | its name |
| `contextID` | string | the context it belongs to |

Ignored when the context does not exist (`contextMissing`) or a tag with this ID exists (`alreadyExists`).

### `TaskTagged`

Puts a tag on an item. Tagging with a tag the item already has changes nothing.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `tagID` | string | the tag |

Applies to an open or completed item. Ignored when the item does not exist (`itemMissing`) or is dropped
(`itemDropped`), and when the tag does not exist or is of another context than the item's (`tagMissing`).

### `TaskUntagged`

Takes a tag off an item.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `tagID` | string | the tag |

Does nothing, and is not counted, when the item does not carry the tag.

### `TagDeleted`

Deletes a tag and takes it off every item that carries it.

| Field | Type | Meaning |
|-------|------|---------|
| `tagID` | string | the tag |

Does nothing, and is not counted, when the tag does not exist.

## Repeating tasks

A repeating task carries a rule, and is a series: finishing an occurrence writes an `EntrySet` (ticked, with the
day, text "Done"), a `TaskDueSet` that moves its due date on by the rule, a `BlockTicked` for each of its blocks
that day, and a `TaskUnscheduled` for a task planned for that day or an earlier one; the task stays open, so nothing
here makes a next task. Logs written before series have the older shape: completing a repeating task or project wrote a `TaskCompleted`
and a `TaskRecurred` (a rule) or `TaskRecycled` (ad hoc), and the next task's ID is derived from the previous one
(`TaskID.recurring`), so two devices completing the same task make the same next task, which replay creates once.
The app still writes `TaskRecurred` for a repeating project, and no longer writes `TaskRecycled`.

### `TaskRepeatSet`

Makes an item repeat by a rule, or stops it repeating.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `rule` | object, optional | the rule from now on; none stops the repeat |

The rule is an object:

| Field | Type | Meaning |
|-------|------|---------|
| `every` | int | how many units apart the occurrences are; less than one reads as one |
| `unit` | `day`, `week`, `month` or `year` | the unit |
| `weekdays` | list of `monday` … `sunday`, optional | the days a weekly rule falls on; none means the weekday of the due date. Only a weekly rule counted from the due date keeps them |
| `afterCompletion` | bool, optional | count the next due date from the day the task is done, not from the previous due date; absent reads as `false` |

A rule never ends. Completing a task keeps its rule, so the next occurrence can copy it. Ignored when the item
does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `TaskRecurred`

Makes the next occurrence of a repeating task, a copy of the previous one as it is at that point in the replay.

| Field | Type | Meaning |
|-------|------|---------|
| `previous` | string | the task that repeats, open or completed |
| `next` | string | the new task's ID |
| `due` | date | its due date |

The copy has the same title, notes, kind, priority, estimate, tags and rule, is ad hoc if the previous was, and
is in the same project if that is open and in its context, else top-level; a project is copied with the items in
it that were not dropped, with new IDs derived from `next`, and without their due or start dates. The due date
keeps the previous one's kind (hard or target) and time of day. Not copied: the planned day, a delegation, a
start date, logged time. Ignored (`alreadyExists`) when `next` exists or `previous` does not exist or is dropped.

### `TaskAdHocSet`

Makes an item ad hoc, or with `false` ordinary again. The app no longer writes it: an ad hoc task is a series with
no rule (`TaskModeSet` to `series`), and the app reads an item with this flag, or with a repeat rule, as a series
whose mode is standalone. Choosing another mode clears the flag and the rule with it. In logs written before
series, an ad hoc task has no schedule: once done, the next one was made at once (`TaskRecycled`).

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |
| `isAdHoc` | bool | ad hoc or not |

Ignored when the item does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `TaskRecycled`

Makes the next of an ad hoc task: a copy of `previous` as `TaskRecurred` makes, with no due date. The app no longer
writes it, and replays it from older logs.

| Field | Type | Meaning |
|-------|------|---------|
| `previous` | string | the ad hoc task, open or completed |
| `next` | string | the new task's ID |

Copied and ignored as `TaskRecurred` is.

## Weekly project review

Projects are reviewed every so many days. A project's next review is the day chosen for it, else one interval
after it was last reviewed (or created). A review interval is a whole number of days on the wire, with 0 for
off; a negative number reads as off.

### `ReviewDefaultSet`

Sets how often projects are reviewed unless a project has an interval of its own. Weekly (7) until set.

| Field | Type | Meaning |
|-------|------|---------|
| `interval` | int | the days between reviews; 0 turns review off |

### `ReviewIntervalSet`

Sets how often one project is reviewed, in place of the default.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the project |
| `interval` | int, optional | the days between reviews, 0 for off; none clears it, so the default applies again |

Ignored when the item does not exist (`itemMissing`) or is not open (`itemNotOpen`).

### `ReviewDateSet`

Chooses the day a project is reviewed next, in place of one interval after the last review, so projects made
together can be spread over the weeks. Reviewing the project drops the choice.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the project |
| `date` | date | the day |

Ignored as `ReviewIntervalSet` is.

### `TaskReviewed`

Marks a project reviewed on a day. Its next review falls one interval after that day, and a chosen day is
dropped.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the project |
| `date` | date | the day reviewed |

Ignored as `ReviewIntervalSet` is.

### `ReviewDatesRestored`

Puts back the two days a project's review keeps, written when undoing a review change, since no other event
clears either day.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the project |
| `lastReviewed` | date, optional | the day it was last reviewed; none if never |
| `nextReview` | date, optional | the day chosen for its next review; none if no day is chosen |

A day left out is cleared. Ignored as `ReviewIntervalSet` is.

## Structure

### `TaskDuplicated`

Makes `copy`, an open item, out of `source`, with everything filed in it.

| Field | Type | Meaning |
|-------|------|---------|
| `source` | string | the item copied, open or completed |
| `copy` | string | the new item's ID |
| `createdOn` | date, optional | the day the copy was made; none when not known |

The copy is in the source's project if that is open and in its context, else top-level. It has the title, notes,
kind, priority, estimate, due date, start date, tags and repeat rule, is ad hoc if the source is, and has a copy
of each item filed in it, open or completed, that was not dropped, with IDs derived from `copy`, keeping their
due and start dates. Not copied: the planned day, a delegation, logged time. Ignored (`alreadyExists`) when
`copy` exists or `source` does not exist or is dropped.

### `TaskSplitOff`

Records that a task is a step split off from another: a copy made by splitting a task.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the step |
| `origin` | string | the task it was split off from |

Apart from this link and the title, the two share nothing. The link only lets the steps of one piece of work be
collected, to set the estimate against the time spent; a step split off from a step leads back to the first task
through the links. Ignored (`invalidPlacement`) unless both are tasks (not projects), open or completed, and
different, and when the origin leads back to the step through the links (it would close a loop). Compact Log writes
the links that stand, not the events.

### `TaskDeleted`

Removes an item for good, open, completed or dropped, with every item filed in it at any depth, and everything
set on them: planned day, due and start dates, tags, repeat, review days, logged time, split links.

| Field | Type | Meaning |
|-------|------|---------|
| `taskID` | string | the item |

Unlike `TaskDropped` nothing is left to show or to bring back, and the ID can never be captured again. Ignored
when the item does not exist (`itemMissing`).

### `ChildrenOrdered`

Puts the items filed in a project in an order.

| Field | Type | Meaning |
|-------|------|---------|
| `parentID` | string | the project |
| `taskIDs` | list of strings | the items in the order wanted |

The items named come first, in that order; those filed in the project and not named keep their order after
them. A name that is not filed in the project, or that comes a second time, is skipped. Ignored when the project
does not exist (`itemMissing`) or is not open (`itemNotOpen`).

## Tips

The tip of the day in the header. A library starts with one tip, `welcome`, until a tip event changes the list;
the welcome tip is then an ordinary tip that can be edited or removed. A tip keeps only its text and the day it
was last shown. None of these events is ever ignored, and Compact Log carries them all over.

### `TipSet`

Writes a tip: adds it at the end of the list, or changes its text if a tip has this ID. The day it was last shown
stays.

| Field | Type | Meaning |
|-------|------|---------|
| `tipID` | string | the tip |
| `text` | string | what it says |

### `TipRemoved`

| Field | Type | Meaning |
|-------|------|---------|
| `tipID` | string | the tip |

### `TipShown`

Records the day a tip was shown on, so the one shown longest ago comes next. The tip shown on a day is the one
with that day.

| Field | Type | Meaning |
|-------|------|---------|
| `tipID` | string | the tip |
| `day` | date | the day |

Does nothing when no tip has this ID.

### `TipsRewound`

Clears the day every tip but one was last shown, so the list can come round again without the tip shown last
coming straight back.

| Field | Type | Meaning |
|-------|------|---------|
| `keeping` | string | the tip that keeps its day |

## Calendar import

An event of a calendar read from an `.ics` file or URL, placed on the user's days. It is identified by the
source calendar, its `UID` and, for one occurrence of a repeating event, its `RECURRENCE-ID`: writing the same
identity again changes the event.

### `CalendarEventImported`

Adds an imported event, or replaces the one with the same `calendarID` + `uid` + `occurrence`.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | the source calendar, as the user's setup named it |
| `uid` | string | the event's `UID` in the source |
| `occurrence` | string, optional | the start of one occurrence of a repeating event as the source writes it (`20261217T090000Z`, the same text as its `RECURRENCE-ID`); left out for an event that does not repeat |
| `contextID` | string | the context whose days show the event |
| `title` | string | the event's summary |
| `start` | date | the first day, in the user's time zone |
| `startMinute` | int, optional | minutes after midnight, 0 to 1439 |
| `end` | date | the last day (for a whole-day event, the last day it covers, not the exclusive `DTEND` of the source) |
| `endMinute` | int, optional | minutes after midnight, 1 to 1440 |

`startMinute` and `endMinute` are both present (a timed event) or both absent (a whole-day event).

Replay ignores the event when the context does not exist (`contextMissing`), or when the times make no stretch
(`invalidPlacement`): `end` before `start`, one minute without the other, a minute outside the day, or on one
day an end that is not after the start. Deleting the context takes its imported events with it. Compact Log
carries these events over, since an export cannot hold them.

### `CalendarEventRemoved`

Takes an imported event off the days, written for each event the user confirmed the source no longer has.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | as in `CalendarEventImported` |
| `uid` | string | as in `CalendarEventImported` |
| `occurrence` | string, optional | as in `CalendarEventImported` |

Ignored (`itemMissing`) when no event has that identity. Compact Log carries it over.

### `CalendarEventMatched`

Matches an imported event to a task: the event is part of the schedule, not an external commitment, and this is the
task it is for. The link has the identity of the event, so importing the event again keeps it. Writing it again
for the same event changes the task. Matching never creates a task.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | as in `CalendarEventImported` |
| `uid` | string | as in `CalendarEventImported` |
| `occurrence` | string, optional | as in `CalendarEventImported` |
| `taskID` | string | the task the event is matched to |

Ignored (`itemMissing`) when no imported event has that identity or the task does not exist. Removing the event
(`CalendarEventRemoved`), deleting the task or deleting the context takes the match away with it; completing the
task does not. Compact Log writes the matches that stand, not the events.

### `CalendarEventUnmatched`

Takes the match off an imported event, which is an external commitment again.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | as in `CalendarEventImported` |
| `uid` | string | as in `CalendarEventImported` |
| `occurrence` | string, optional | as in `CalendarEventImported` |

Ignored (`itemMissing`) when the event is not matched. Compact Log writes the matches that stand, not the events.
