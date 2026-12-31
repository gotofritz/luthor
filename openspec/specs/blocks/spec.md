# blocks Specification

## Purpose

A block is a stretch of a day's calendar with a start and an end, either for a task or untracked (a break, a
meeting). This spec holds how blocks are made, laid out and sized, and what ticking one does. How finished blocks are
selected and dragged is in `day-calendar`, and what a block does to the entry it is for is in `entries-and-steps`. The
events are `BlockSet`, `BlockRemoved` and `BlockTicked` in `docs/event-reference.md`; the user-facing description is in
`docs/user-guide.md`, "Today".

## Requirements

### Requirement: Planning and blocks
Planning a task for another day SHALL take its blocks off the day it leaves, and blocks on other days SHALL stay. Taking
a task off a day SHALL remove its blocks there. A block of a task planned for no day SHALL plan it for that day. The
blocks of a task that is done SHALL stay where they were, and deleting the task or taking it to another context SHALL
take its blocks with it.

#### Scenario: Planned for another day
- **WHEN** a task with blocks is planned for another day
- **THEN** its blocks leave the old day

#### Scenario: A block plans the task
- **WHEN** a block is added for a task planned for no day
- **THEN** the task is planned for that day

#### Scenario: A task that is done
- **WHEN** a task with blocks is completed
- **THEN** its blocks stay where they were

#### Scenario: The task is deleted
- **WHEN** a task with blocks is deleted
- **THEN** its blocks go with it

### Requirement: Untracked blocks
An untracked block SHALL have a title, trimmed, and hours inside the day: a blank title SHALL become Break, bad hours
SHALL be refused, updating it SHALL move it, an unchanged update SHALL write nothing and an unknown block SHALL be
refused. Tasks SHALL flow round it, and it SHALL go with its context.

#### Scenario: Added
- **WHEN** an untracked block is added with a title
- **THEN** it is written with the title trimmed

#### Scenario: A blank title
- **WHEN** an untracked block is added with no title
- **THEN** it is called Break

#### Scenario: Tasks go round it
- **WHEN** a task would start inside an untracked block
- **THEN** the task goes after the block

### Requirement: No overlaps
Tasks and blocks SHALL never overlap: a task given a time in another's way SHALL move to the end of it, a task or block
dropped on another SHALL win its place and the other SHALL move to its end, and a longer estimate SHALL push the tasks
after it later. Imported calendar events SHALL never move: tasks and blocks go round them.

#### Scenario: In the way
- **WHEN** a task is given a time in another task's way
- **THEN** it moves to the end of the other

#### Scenario: Dropped on another
- **WHEN** a task is dropped on another task's place
- **THEN** it wins the place and the other moves to its end

#### Scenario: A longer estimate
- **WHEN** a task's estimate grows
- **THEN** the tasks after it move later

#### Scenario: Round an event
- **WHEN** a task would start inside an imported event
- **THEN** it goes after the event, and the event does not move

### Requirement: Ticking a block
Ticking a block SHALL lock it in its place while the others go round it, and unticking it SHALL let it move again.
Ticking a block that does not exist SHALL be ignored, and ticking it as it is SHALL write nothing. Setting a ticked block
again SHALL leave it ticked.

#### Scenario: A ticked block keeps its place
- **WHEN** a block is ticked and another is put on it
- **THEN** the ticked one stays and the other goes round

#### Scenario: Unticked
- **WHEN** a ticked block is unticked
- **THEN** it can move again

### Requirement: Blocks follow the estimate
When the estimate of a task changes, its open blocks from today on SHALL take the new length and keep their start, except
one sized by hand and a ticked one, and SHALL stop at the end of the day. Clearing the estimate SHALL size them to the
context's default. A new length SHALL mark a block as sized by
hand, unless it is the estimate, and the mark SHALL survive a move, a compaction and an undo. Moving a task to another
day SHALL take its open blocks along, and a ticked block SHALL stay as history.

#### Scenario: The block follows
- **WHEN** the estimate of a task with one block changes
- **THEN** the block takes the new length and keeps its start

#### Scenario: Sized by hand
- **WHEN** a block is given a length other than the estimate
- **THEN** it is marked as sized by hand, and the mark is kept when it is moved

#### Scenario: Ticked blocks keep their length
- **WHEN** the estimate changes
- **THEN** a ticked block keeps its length

#### Scenario: Moved to another day
- **WHEN** a task is moved to another day
- **THEN** its open blocks move with their times and its ticked blocks stay

#### Scenario: A start time makes a block
- **WHEN** a planned task is given a start time
- **THEN** it has a block as long as its estimate from that time, which follows the estimate

### Requirement: Undo
Adding, changing, ticking and removing a block, of a task or untracked, SHALL each be undone as one step, a removed
block coming back as it was, with its tick.

#### Scenario: Undo and redo
- **WHEN** a block is added and undone and then redone
- **THEN** it is taken off and then put back

#### Scenario: A removed block
- **WHEN** a ticked block is removed and undone
- **THEN** it comes back ticked

### Requirement: A task has any number of blocks
A task SHALL have any number of blocks, on one day or several, each with its own start and length, and any number of
them open. Setting a block again SHALL change its times, and removing it SHALL take it off the day.

#### Scenario: Several blocks on a day
- **WHEN** a task is given two blocks on a day
- **THEN** each is laid out with its own start and length

#### Scenario: Blocks on several days
- **WHEN** a task has blocks on two days
- **THEN** it is on both days, and both survive a relaunch

#### Scenario: Setting again and removing
- **WHEN** a block is set again and then removed
- **THEN** the first changes its times and the second takes it off the day

#### Scenario: A second open block
- **WHEN** a task with an open block is given another
- **THEN** it has both

#### Scenario: Add Another Block
- **WHEN** another block of a task is added
- **THEN** it takes the first gap, as long as the estimate, after the task's latest block

### Requirement: Blocks and the plan
A block SHALL put its task on the block's day. A block for a task that does not exist, or with hours that do not fit a
day, SHALL be ignored. A task with blocks SHALL have no implicit slot from its estimate, and a task with none SHALL
keep following the plan with the length of its estimate.

#### Scenario: A task with no blocks flows
- **WHEN** a task has no blocks
- **THEN** it follows the plan with the length of its estimate

#### Scenario: Bad hours
- **WHEN** a block is set with hours that do not fit a day
- **THEN** it is refused

### Requirement: A block is named after its task and its entry
A block of a task on the hour grid (planned or finished), its tooltip and the picture dragged with it SHALL be named
`<task title> - <entry text>` when the block is for an entry that has text of its own. A block with no entry, or one whose
entry is only the placeholder dash, and a task that follows the plan with no block, SHALL be named by the task's title alone.

#### Scenario: A block is named after its entry
- **WHEN** a task "john lunch" has entries "invite" and "research recipes", each with a block
- **THEN** the blocks are named "john lunch - invite" and "john lunch - research recipes"

#### Scenario: A block with no entry text
- **WHEN** a block has no entry, or its entry is a dash
- **THEN** it is named by the task's title alone
