# entries-and-steps Specification

## Purpose

A task has a mode, standalone (done once), steps (one job in several parts) or series (a standing job done many times),
and a list of entries: a step of a task in steps mode, or one time a series was done. This spec holds what the mode
and the entries are, how ticking an entry and a block go together, and what Done for now, Finished and splitting a task
into steps do. What finishing an occurrence of a series does to its dates is in `repeating-tasks`. The events are
`TaskModeSet`, `EntrySet` and `EntryRemoved`; the user-facing description is in `docs/guide.md`, "Cards".

## Requirements

### Requirement: The mode of a task
A task SHALL be standalone until it is given a mode, the last mode set SHALL win in any arrival order, and setting the
mode it has SHALL write nothing. Changing the mode SHALL leave the entries alone and be undone by setting the mode it
had. A mode for a task that does not exist SHALL be set aside.

#### Scenario: Standalone to begin with
- **WHEN** a task is captured
- **THEN** it is standalone

#### Scenario: The last mode wins
- **WHEN** two modes are set for a task in either arrival order
- **THEN** the one set last wins

#### Scenario: Same mode
- **WHEN** a task is given the mode it has
- **THEN** nothing is written

#### Scenario: Entries stay
- **WHEN** the mode of a task with entries is changed
- **THEN** its entries are as they were

#### Scenario: Undoing a mode
- **WHEN** a mode change is undone
- **THEN** the task has its old mode and the entries as they are

### Requirement: Entries
An entry SHALL have its own ID, text and optionally a tick, a day, a start time and minutes, and entries SHALL come in
the order they were written, a new one at its position or last. Adding an entry SHALL write one event with its text
trimmed, changing one SHALL replace all of it and write nothing when nothing changes, and removing one SHALL write one
event. A blank text, negative minutes, a start time below zero, a task that is not open and an entry that is not there
SHALL be refused or set aside. Entries written by two devices at once SHALL all stay, in the same order whatever order
they arrive in.

#### Scenario: Added
- **WHEN** an entry is added with text around by spaces
- **THEN** one event is written with the text trimmed

#### Scenario: Changed
- **WHEN** an entry is changed
- **THEN** all of it is replaced and its place is kept

#### Scenario: Refused
- **WHEN** an entry has blank text or negative minutes
- **THEN** it is refused

#### Scenario: Removed
- **WHEN** an entry is removed
- **THEN** one event is written, and one that is not there is set aside

#### Scenario: Two devices at once
- **WHEN** two devices add entries to the same task at the same time
- **THEN** all of them stay, in the same order on both

#### Scenario: A completed task
- **WHEN** a task is completed
- **THEN** it keeps its entries and takes no new ones

#### Scenario: Deleted
- **WHEN** a task is deleted
- **THEN** its entries go with it

#### Scenario: Duplicated
- **WHEN** a task is duplicated
- **THEN** the copy has the mode and entries with IDs of their own

#### Scenario: Undo
- **WHEN** adding, changing and removing an entry are undone
- **THEN** each is taken back, and a removed entry comes back in its place

### Requirement: Ticking an entry
Ticking an entry that has no times SHALL give it the day and time it was ticked and no duration. Ticking an entry while
the task has a block that day SHALL give it the block's times, and ticking one that has times SHALL keep them.
Unticking SHALL clear the tick and the times. An entry added to a task in steps mode or to a series SHALL start
unticked, and ticking one step SHALL tick only that step.

#### Scenario: Stamped
- **WHEN** an entry with no times is ticked
- **THEN** it has the day and time it was ticked and no duration

#### Scenario: Takes the block's times
- **WHEN** an entry is ticked while the task has a block that day
- **THEN** it has the block's start and length

#### Scenario: Unticked
- **WHEN** a ticked entry is unticked
- **THEN** its tick and its times are cleared

#### Scenario: One step
- **WHEN** one step of a task in steps mode is ticked
- **THEN** only that step is ticked and the task stays open

### Requirement: A block and its entry
Ticking a block of a task SHALL tick the entry it is for and take the block's own day, ticking it twice SHALL tick and
untick it, and the number of entries SHALL never change. Unticking an entry SHALL untick its block. The block of a
standalone task SHALL be ticked on its own with no entry made. A new block of a task SHALL be for the first entry that
is not ticked and has no block, or SHALL make a step or occurrence called a dash when there is none, for a series or
steps and not for a standalone task. Removing a block SHALL take away the dash made for it, and an entry the user wrote
or one that is ticked SHALL stay.

#### Scenario: A tick goes both ways
- **WHEN** a block with an entry is ticked
- **THEN** the block and its entry are ticked on the block's day

#### Scenario: Ticked twice
- **WHEN** a block is ticked and unticked
- **THEN** both are unticked and the number of entries is unchanged

#### Scenario: A standalone block
- **WHEN** the block of a standalone task is ticked
- **THEN** it is ticked on its own with no entry made

#### Scenario: A block takes the first free step
- **WHEN** a block is added to a task with an unticked step that has no block
- **THEN** the block is for that step

#### Scenario: A dash is made
- **WHEN** a block is added to a series with no free entry
- **THEN** an entry called a dash is made for it

#### Scenario: A removed block
- **WHEN** a block is removed
- **THEN** the dash made for it goes, and an entry the user wrote stays

### Requirement: Done for now and Finished
Done for now SHALL tick a block and the step it is for with the block's day, start and length and leave the task open.
Finished SHALL also complete the task, dropping the steps not ticked, and for a series complete it with no entry made
and no copy. The default outcome SHALL be Done for now, and Finished for the last open step. Task finished SHALL
complete the whole task, and Undo SHALL bring a dropped step back.

#### Scenario: Done for now
- **WHEN** a block is ticked as Done for now
- **THEN** the block and its step are ticked with the block's times and the task stays open

#### Scenario: Finished
- **WHEN** a block is ticked as Finished
- **THEN** the task is completed and the steps not ticked are dropped

#### Scenario: The default
- **WHEN** the block of the last open step is ticked
- **THEN** the default outcome is Finished

#### Scenario: Finishing drops the open steps
- **WHEN** a task is finished with a step still open
- **THEN** the step is dropped, and Undo brings it back

### Requirement: Splitting a task into steps
Splitting a standalone task SHALL make it one task in steps mode with two steps and a block for each, and no copy. A
task not yet started SHALL split in halves; one under way SHALL end its first part now and give the second the rest;
and one already over its estimate SHALL give the second a minute from now. Deferring the second part SHALL leave a step
with no block. A series SHALL not be split. One undo SHALL take back the steps, their blocks and the mode, and redo
SHALL split again.

#### Scenario: Two steps and a block each
- **WHEN** a task is split
- **THEN** it has two steps, each with a block on the same day, and there is no second task

#### Scenario: Not yet started
- **WHEN** a task not yet started is split
- **THEN** the first part is the first half and the second part the second half

#### Scenario: Under way
- **WHEN** a task under way is split
- **THEN** the first part ends now and the second takes the rest of the estimate

#### Scenario: Deferred
- **WHEN** the second part is deferred
- **THEN** it is a step with no block, and the task stays on the day with the first

#### Scenario: A series
- **WHEN** a series is split
- **THEN** nothing changes

#### Scenario: One undo
- **WHEN** a split is undone
- **THEN** the steps, their blocks and the mode are taken back
