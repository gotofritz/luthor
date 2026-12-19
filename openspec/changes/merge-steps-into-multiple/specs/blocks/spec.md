# Spec Delta

## MODIFIED Requirements

### Requirement: Blocks follow the estimate
A standalone task's one block SHALL take the new length when the estimate changes and keep its start, and SHALL stop at
the end of the day. Clearing the estimate SHALL size it to the context's default. For a task in multiple mode, the open blocks
from today on SHALL be resized, except one sized by hand and a ticked one. A new length SHALL mark a block as sized by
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
