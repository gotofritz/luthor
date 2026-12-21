## MODIFIED Requirements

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

## ADDED Requirements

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
