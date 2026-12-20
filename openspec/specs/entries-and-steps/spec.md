# entries-and-steps Specification

## Purpose

A task has a mode, standalone (done once) or multiple (a task of several parts, or a standing job done many times),
and a list of entries: a part of a multiple task, or one time it was done. This spec holds what the mode
and the entries are, how ticking an entry and a block go together, and what Done for now, Finished and splitting a task
into entries do. What finishing an occurrence of a repeating task does to its dates is in `repeating-tasks`. The events are
`TaskModeSet`, `EntrySet` and `EntryRemoved`; the user-facing description is in `docs/guide.md`, "Cards".

## Requirements

### Requirement: The mode of a task
A task SHALL be standalone until it is given a mode, which is standalone (done once) or entries (done in parts or
many times, with a list of entries). The last mode set SHALL win in any arrival order, and setting the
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
Unticking SHALL clear the tick and the times. An entry added to a task in multiple mode SHALL start
unticked, and ticking one entry SHALL tick only that entry.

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
- **WHEN** one entry of a task in multiple mode is ticked
- **THEN** only that entry is ticked and the task stays open

### Requirement: A block and its entry
A block and the entry it is for SHALL be two views of the same thing: ticking or unticking one SHALL tick or untick the
other, and changing the day or start of one SHALL change the other's. Ticking a block of a task SHALL tick the entry it
is for and take the block's own day, ticking it twice SHALL tick and untick it, and the number of entries SHALL never
change. Unticking an entry SHALL untick its block. The block of a
standalone task SHALL be ticked on its own with no entry made. A new block of a task SHALL be for the first entry that
is not ticked and has no block, which takes the block's day and start, or SHALL make an entry called a dash when there is none, for a task in multiple mode
and not for a standalone task. Removing a block SHALL take away the dash made for it, and an entry the user wrote
or one that is ticked SHALL stay.

#### Scenario: A tick goes both ways
- **WHEN** a block with an entry is ticked
- **THEN** the block and its entry are ticked on the block's day

#### Scenario: A block moved
- **WHEN** a block with an entry is moved to another day or time
- **THEN** its entry has that day and start

#### Scenario: An entry moved
- **WHEN** the day of an entry that has a block is changed
- **THEN** its block is on that day

#### Scenario: Ticked twice
- **WHEN** a block is ticked and unticked
- **THEN** both are unticked and the number of entries is unchanged

#### Scenario: A standalone block
- **WHEN** the block of a standalone task is ticked
- **THEN** it is ticked on its own with no entry made

#### Scenario: A block takes the first free step
- **WHEN** a block is added to a task in multiple mode with an unticked entry that has no block
- **THEN** the block is for that entry

#### Scenario: A dash is made
- **WHEN** a block is added to a task in multiple mode with no free entry
- **THEN** an entry called a dash is made for it

#### Scenario: A removed block
- **WHEN** a block is removed
- **THEN** the dash made for it goes, and an entry the user wrote stays

### Requirement: Done for now and Finished
Ticking a block of a task in multiple mode SHALL be Done for now: it ticks the block and the entry it is for with the
block's day, start and length, and leaves the task open; for a task with a repeat rule it also finishes the occurrence
the block is for (see `repeating-tasks`). Finished, in the block's menu, SHALL do the same and also
complete the task, dropping the entries not ticked, with no copy. A block SHALL NOT finish its task because it is the
last one, or its entry the last one open. Task finished SHALL complete the whole task whatever its mode, dropping the
entries not ticked, and Undo SHALL bring a dropped entry back.

#### Scenario: Done for now
- **WHEN** a block is ticked as Done for now
- **THEN** the block and its entry are ticked with the block's times and the task stays open

#### Scenario: Finished
- **WHEN** a block is ticked as Finished
- **THEN** the task is completed and the entries not ticked are dropped

#### Scenario: The default
- **WHEN** the block of the last open entry is ticked
- **THEN** it is Done for now and the task stays open

#### Scenario: Finishing drops the open steps
- **WHEN** a task in multiple mode is finished with an entry still open
- **THEN** the entry is dropped, and Undo brings it back

### Requirement: Splitting a task into entries
Splitting a standalone task, or a task in multiple mode with no repeat rule, SHALL make it one task in multiple mode with
two entries and a block for each, and no copy; a task already in multiple mode gets one new entry after the entry of the
block. A task not yet started SHALL split in halves; one under way SHALL end its first part now and give the second the
rest; and one already over its estimate SHALL give the second a minute from now. Deferring the second part SHALL leave
an entry with no block. A task with a repeat rule SHALL not be split. One undo SHALL take back the entries, their
blocks and the mode, and redo SHALL split again.

#### Scenario: Two steps and a block each
- **WHEN** a task is split
- **THEN** it has two entries, each with a block on the same day, and there is no second task

#### Scenario: Not yet started
- **WHEN** a task not yet started is split
- **THEN** the first part is the first half and the second part the second half

#### Scenario: Under way
- **WHEN** a task under way is split
- **THEN** the first part ends now and the second takes the rest of the estimate

#### Scenario: Deferred
- **WHEN** the second part is deferred
- **THEN** it is an entry with no block, and the task stays on the day with the first

#### Scenario: A series
- **WHEN** a task with a repeat rule is split
- **THEN** nothing changes

#### Scenario: One undo
- **WHEN** a split is undone
- **THEN** the entries, their blocks and the mode are taken back
