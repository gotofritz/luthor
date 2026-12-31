# entries-and-steps Specification

## Purpose

A task has a list of entries: a part of the task, or one time it was done. There is no stored mode: a task with no
entries is a plain one-off task, one with entries is done in sittings, and one with a repeat rule comes back. This spec holds
what the entries are, how ticking an entry and a block go together, Log Done and Task finished, planning a task from the
date of an entry, and what Done for now, Finished and splitting a task into entries do. What finishing an occurrence of a
repeating task does to its dates is in `repeating-tasks`. The events are `EntrySet` and `EntryRemoved` (`TaskModeSet` is
read and ignored); the user-facing description is in `docs/user-guide.md`, "Cards".

## Requirements

### Requirement: Entries
An entry SHALL have its own ID, text and optionally a tick, a day, a start time and minutes, and entries SHALL come in
the order they were written, a new one at its position or last. Adding an entry SHALL write one event with its text
trimmed, changing one SHALL replace all of it and write nothing when nothing changes, and removing one SHALL take the blocks
that are for it off too, ticked or not, writing a removal for each block and then one for the entry, as one step to undo. A blank text, negative minutes, a start time below zero, a task that is not open and an entry that is not there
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
- **WHEN** an entry with no block is removed
- **THEN** one event is written, and one that is not there is set aside

#### Scenario: Removed with its blocks
- **WHEN** an entry that has a block is removed, the block ticked or not
- **THEN** the block is removed with it and the task's other entries and blocks stay

#### Scenario: Removal undone
- **WHEN** the removal of an entry that had a block is undone
- **THEN** the entry is back in its place and so is its block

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
Unticking SHALL clear the tick and the times. An entry added by hand to a task SHALL start unticked, and ticking one
entry SHALL tick only that entry. A line of plain information, which has no tick, SHALL stay as it is.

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
- **WHEN** one entry of a task is ticked
- **THEN** only that entry is ticked and the task stays open

### Requirement: A block and its entry
A block and the entry it is for SHALL be two views of the same thing: ticking or unticking one SHALL tick or untick the
other, and changing the day or start of one SHALL change the other's. A new block of a task SHALL be for the first entry
that is not ticked and has no block, which takes the block's day and start, and for no entry when there is none.
Ticking a block that is for no entry SHALL make a ticked entry for it, called a dash, with the block's day, start and
length. Ticking a block twice SHALL tick and untick it and its entry, and leave the one entry. Unticking an entry SHALL
untick its block.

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
- **THEN** both are unticked and the task has the one entry the first tick made

#### Scenario: A block with no entry
- **WHEN** a block that is for no entry is ticked
- **THEN** a ticked entry, a dash, is made for it with the block's day, start and length

#### Scenario: A block takes the first free step
- **WHEN** a block is added to a task with an unticked entry that has no block
- **THEN** the block is for that entry

#### Scenario: A dash is made
- **WHEN** a block is added to a task with no free entry
- **THEN** it is for no entry, and no entry is made until it is ticked

#### Scenario: A removed block
- **WHEN** a block is removed
- **THEN** the entries of the task are as they were

### Requirement: Done for now and Finished
Ticking a block SHALL be Done for now whatever the task: it ticks the block and the entry it is for with the block's
day, start and length, and leaves the task open; for a task with a repeat rule it also finishes the occurrence the block
is for (see `repeating-tasks`). Finished, in the block's menu, SHALL do the same and also complete the task, dropping
the entries not ticked. A block SHALL NOT finish its task because it is the last one, or its entry the last one open.

#### Scenario: Done for now
- **WHEN** a block is ticked as Done for now
- **THEN** the block and its entry are ticked with the block's times and the task stays open

#### Scenario: Finished
- **WHEN** a block is ticked as Finished
- **THEN** the task is completed and the entries not ticked are dropped

#### Scenario: The default
- **WHEN** the block of the last open entry, or of a task with no entry, is ticked
- **THEN** it is Done for now and the task stays open

#### Scenario: Finishing drops the open entries
- **WHEN** a task is finished with an entry still open
- **THEN** the entry is dropped, and Undo brings it back

### Requirement: Splitting a task into entries
Splitting an open task that has no repeat rule SHALL give it two entries and a block for each, with no copy; a task that
has entries already gets one new entry after the entry of the block. A task not yet started SHALL split in halves;
one under way SHALL end its first part now and give the second the rest; and one already over its estimate SHALL give
the second a minute from now. Deferring the second part SHALL leave an entry with no block. A task with a repeat rule
SHALL not be split. One undo SHALL take back the entries and their blocks, and redo SHALL split again.

#### Scenario: Two entries and a block each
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

#### Scenario: A task with a repeat rule
- **WHEN** a task with a repeat rule is split
- **THEN** nothing changes

#### Scenario: One undo
- **WHEN** a split is undone
- **THEN** the entries and their blocks are taken back

### Requirement: Task finished
Task finished SHALL complete the whole task, also one with a repeat rule, and drop the entries not ticked, as Finished
does. Undo SHALL bring a dropped entry back.

#### Scenario: A repeating task is finished
- **WHEN** Task finished is chosen on a task with a repeat rule
- **THEN** the task is completed and no next occurrence is made

### Requirement: Log Done
The menu and the card of an open task SHALL offer Log Done, which logs one time the task was done without completing it:
an entry "Done", ticked, with the day and the start and length of the task's first block that day not ticked (which it
ticks), or else the time now and no length. A task planned for that day or an earlier one SHALL then be planned for no
day. A task with a repeat rule SHALL not offer it, because its tick does the same and moves the rule on.

#### Scenario: Logged now
- **WHEN** Log Done is chosen on an open task with no block that day
- **THEN** its entries end with a ticked "Done" with the day and the time now and no length, and the task is still open

#### Scenario: Logged with a block
- **WHEN** Log Done is chosen on a task with an open block that day
- **THEN** the entry has the block's start and length and the block is ticked

#### Scenario: Off the day
- **WHEN** Log Done is chosen on a task planned for today
- **THEN** it is planned for no day

#### Scenario: Not for a repeating task
- **WHEN** the menu of a task with a repeat rule is built
- **THEN** it does not offer Log Done

### Requirement: Scheduling from an entry
An entry that is not ticked and has no block SHALL show its date as a control, and a calendar icon beside it, or in its
place when it has no date. Clicking the date SHALL plan the task for that day and put a block for that entry on it, in the
first gap (from now on today, else from the start of the day) and as long as the task's estimate, also when the task is
planned for the day already. Choosing a day from the calendar icon SHALL do the same, giving the entry that day; its popover SHALL offer Today and Tomorrow as buttons above the day picker, so that today can be chosen while the picker already shows it. The block
SHALL be for that entry, whichever entries come before it, and the choice SHALL be one step to undo. A day with no room
SHALL leave everything as it was. A ticked entry that has no block SHALL show its date as text only, and the date of an entry that has a block SHALL show that block instead (see "Showing the block of an entry").

#### Scenario: Clicking a date
- **WHEN** the date of an unticked entry that has no block is clicked on a task planned for another day
- **THEN** the task is planned for the entry's date, with its open blocks taken along, and the entry has a block there

#### Scenario: Already planned that day
- **WHEN** the date of an unticked entry that has no block is clicked on a task already planned for that day
- **THEN** a block for that entry is put on the day, and the task's other blocks stay

#### Scenario: A chosen entry
- **WHEN** two entries dated today are not ticked and have no block, and the date of the second is clicked
- **THEN** the new block is for the second entry, and the first is left as it was

#### Scenario: Changing a date
- **WHEN** a day is chosen from the calendar icon of an unticked entry that has no block and a date
- **THEN** the entry has the chosen day, the task is planned for it and the entry has a block there

#### Scenario: An entry with no date
- **WHEN** a day is chosen from the calendar icon of an entry with no date
- **THEN** the entry has that date and a block, and the task is planned for it, in one step to undo

#### Scenario: Today from the icon
- **WHEN** Today is pressed in the popover of the calendar icon of an unticked entry that has no block and no date
- **THEN** the entry has today's date and a block there, as when today is picked from the day picker

#### Scenario: Tomorrow from the icon
- **WHEN** Tomorrow is pressed in the popover of the calendar icon of an unticked entry that has no block
- **THEN** the entry has tomorrow's date and a block there

#### Scenario: No room
- **WHEN** the date of an entry is clicked on a day with no room left for a block
- **THEN** nothing is written and the window says there is no room

#### Scenario: A someday task
- **WHEN** the date of an entry of a someday task is clicked
- **THEN** the task is promoted to no priority, planned for the day and the entry has a block there, in one step to undo

#### Scenario: History is text
- **WHEN** the entry is ticked and has no block
- **THEN** its date is shown as text and cannot be clicked

### Requirement: Editing an entry keeps its details in view
Clicking the text of an entry SHALL edit the text alone: its date, start and minutes SHALL stay visible beside the field and
SHALL not change, and clicking a date or the calendar icon SHALL never start editing the text.

#### Scenario: The date stays while editing
- **WHEN** the text of an entry with a date is clicked
- **THEN** the field holds the text, the date and times stay shown before it, and saving changes the text only

#### Scenario: The date is its own target
- **WHEN** the date of an unticked entry is clicked
- **THEN** the text is not put into editing

### Requirement: The block made for an entry is shown
When a block is made for an entry by clicking its date, or by choosing a day from its calendar icon, the Today view
SHALL be shown in Plan mode, whichever view the window was on, on the day of the block, the hour grid SHALL scroll so that
the middle of the block is at the middle of the grid, and the task SHALL be selected, so that its block is the selected one
and its card is shown. When nothing is made, the view, the day shown, the selection and the scroll SHALL stay as they were.

#### Scenario: The block is centred
- **WHEN** the date of an entry is clicked and a block is made for it on the day shown
- **THEN** the grid is asked to put the middle of that block at its middle

#### Scenario: Another day
- **WHEN** the date of an entry is clicked while the plan shows another day than the entry's
- **THEN** the plan shows the entry's day and the grid is asked to centre the block

#### Scenario: From another view
- **WHEN** the date of an entry is clicked on the Projects view and a block is made for it
- **THEN** the Today view is shown on the day of the block, with the grid asked to centre it, and the task is selected

#### Scenario: From Review
- **WHEN** a block is made for an entry while Today is in Review mode
- **THEN** Today is in Plan mode on the day of the block

#### Scenario: Nothing made
- **WHEN** the date of an entry is clicked on a day with no room for a block
- **THEN** the view and the day shown stay, nothing is selected and the grid is not asked to scroll

### Requirement: Showing the block of an entry
The date, start and length shown before an entry that has a block, ticked or not, SHALL be a control: clicking it SHALL show
the Today view in Plan mode on the day of the block, scroll the hour grid so that the middle of the block is at the middle of
the grid and select the task, as when a block is made for an entry, and SHALL write nothing and not start editing the text.

#### Scenario: An open block
- **WHEN** the day and times of an entry that has an open block are clicked
- **THEN** the plan shows the day of the block and the grid is asked to centre it

#### Scenario: Shown from another view
- **WHEN** the day and times of an entry that has a block are clicked on the Projects view
- **THEN** the Today view is shown on the day of the block, the grid is asked to centre it and the task is selected

#### Scenario: A done block
- **WHEN** the day and times of a ticked entry that has a ticked block are clicked
- **THEN** the plan shows the day of the block and the grid is asked to centre it

#### Scenario: Nothing is written
- **WHEN** the day and times of an entry with a block are clicked
- **THEN** the log is as it was and the text is not put into editing
