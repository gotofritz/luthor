# Spec Delta

## REMOVED Requirements

### Requirement: Blocks of a task
**Reason**: A task is no longer limited to one open block, so the requirement is split in two, without the limit.
**Migration**: See "A task has any number of blocks" and "Blocks and the plan".

## ADDED Requirements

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

## MODIFIED Requirements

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
