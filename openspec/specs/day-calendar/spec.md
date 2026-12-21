# day-calendar Specification

## Purpose

What the blocks on a day's calendar do when the user clicks or edits them. It starts with finished blocks, which stay
on the calendar where they stood, and is where the rest of the calendar's behaviour is written down as it is specified.

## Requirements

### Requirement: A finished block can be selected
Clicking a finished block, the block of a completed task or a ticked block of a task that is still open, SHALL select
its task and show its card. The card of a completed task SHALL say it is completed, offer Reopen and not allow edits;
the card of an open task SHALL be as usual.

#### Scenario: Card of a completed task
- **WHEN** a block of a completed task is clicked on Today
- **THEN** the task's card is shown, says it is completed and offers Reopen

#### Scenario: Card of a ticked block's task
- **WHEN** a ticked block of a task that is still open is clicked on Today
- **THEN** the task's card is shown and can be edited

### Requirement: A finished block can be dragged
A finished block SHALL be dragged to another time on its day like a planned block, with the same effect as Edit Times:
the block takes the new times, the ticked entry it is for takes the new start and length, and the task's estimate and
whether it is done SHALL NOT change. A finished block SHALL NOT land on another finished block or on an imported event,
and nothing else dropped on a finished block SHALL stay there.

#### Scenario: Dragged to a new time
- **WHEN** a finished block of a completed task is dragged to a free time
- **THEN** it has the new start, keeps its length and the task is still completed

#### Scenario: Dragged ticked block of a series
- **WHEN** a ticked block of a task in multiple mode is dragged to a free time
- **THEN** the block and the entry it is for have the new start and the same length, and the entry is still ticked

#### Scenario: Dropped on another finished block
- **WHEN** a finished block is dragged onto another finished block
- **THEN** it lands after that block, and neither overlaps the other

#### Scenario: Something dropped on a finished block
- **WHEN** a planned block is dropped on a finished block
- **THEN** the finished block stays where it is and the planned one goes round it

### Requirement: A finished block can be taken back
The menu of a finished block SHALL offer Reopen for the block of a completed task, which reopens the task, and Mark
Block Not Done for a ticked block of a task that is still open, which unticks the block and leaves the task open.

#### Scenario: Reopened from the block of a completed task
- **WHEN** Reopen is chosen on the block of a completed task
- **THEN** the task is open again and its block is no longer shown as done

#### Scenario: Unticked from a ticked block
- **WHEN** Mark Block Not Done is chosen on a ticked block of an open task
- **THEN** the block is not ticked and the task is still open

### Requirement: Edit Times on a finished block
Every finished block, of a standalone task or a task in multiple mode, SHALL offer Edit Times. Applying new times SHALL move the block
and SHALL change what was logged: the ticked entry the block is for takes the block's day, new start and new length.
The task's estimate and whether it is done SHALL not change.

#### Scenario: A completed standalone task
- **WHEN** the times of the block of a completed standalone task are changed
- **THEN** the block has the new times and the task is still completed

#### Scenario: A ticked block of a series
- **WHEN** the times of a ticked block of a task in multiple mode are changed
- **THEN** the block has the new times and the entry it is for is still ticked, with the new start and length

#### Scenario: A ticked block of steps
- **WHEN** the times of a ticked block of a task in multiple mode are changed
- **THEN** the block has the new times and the entry it is for is still ticked, with the new start and length

#### Scenario: The estimate stays
- **WHEN** the times of a finished block are changed to a different length
- **THEN** the task's estimate is as before

### Requirement: Add Another Block on a finished block
Add Another Block SHALL be offered on a finished block for a task in multiple mode that is still open, and for a
standalone task that is still open and has no open block, a ticked one being history. It SHALL NOT be offered for a
standalone task that has an open block, nor for a completed task in multiple mode. A completed standalone task is
covered by "Add Another Block on a completed standalone task".

#### Scenario: Offered on a ticked block of an open series
- **WHEN** the menu of a ticked block of an open task in multiple mode is opened
- **THEN** it offers Add Another Block

#### Scenario: A standalone task
- **WHEN** the menu of a ticked block of an open standalone task with no open block is opened
- **THEN** it offers Add Another Block, and the new block is an open one

#### Scenario: A standalone task with an open block
- **WHEN** the menu of a ticked block of a standalone task that has another, open block is opened
- **THEN** it does not offer Add Another Block

#### Scenario: A completed task
- **WHEN** the menu of a block of a completed task in multiple mode is opened
- **THEN** it does not offer Add Another Block

### Requirement: Add Another Block on a completed standalone task
Add Another Block SHALL be offered on the block of a completed standalone task, and on the row of one that has no block.
Choosing it SHALL, as one step to undo: make the task multiple; make what was done the first entry of its History,
ticked, with the day it was done and, from its done block, the start and length, the block being that entry's;
reopen the task; and add an unticked entry with a new, open block on the day shown. A completed task with no block
gets its entry with the day only.

#### Scenario: A completed standalone task offers it
- **WHEN** the menu of the block of a completed standalone task is opened
- **THEN** it offers Add Another Block

#### Scenario: A done task goes on
- **WHEN** Add Another Block is chosen on the block of a completed standalone task
- **THEN** the task is open and in multiple mode, its History starts with an entry ticked on the day it was done with
  its block's start and length, the block is that entry's and stays ticked, and it has an unticked entry with an open
  block on the day shown

#### Scenario: A done task with no block goes on
- **WHEN** Add Another Block is chosen on a completed standalone task that has no block
- **THEN** its History starts with an entry ticked on the day it was done, and it has an unticked entry with an open
  block on the day shown

#### Scenario: One Undo takes it back
- **WHEN** Add Another Block on a completed standalone task is undone
- **THEN** the task is completed and standalone again, with no entry and its one block ticked as it was
