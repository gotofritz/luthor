# Spec Delta

## MODIFIED Requirements

### Requirement: Done and not done
The review of a day SHALL list as done the tasks planned for that day that were completed, in the order they were
completed, and as not done the tasks still planned for it, in the order of the plan. A task never planned for the day
SHALL be in neither list, and a dropped task SHALL be gone from the review. A task completed along with its project SHALL
count as done on the day it was planned for, a reopened task SHALL no longer be done but be planned for its day again,
and another context's tasks SHALL never be reviewed. A task in multiple mode with an entry ticked that day
SHALL be done for the day.

#### Scenario: Done and not done
- **WHEN** a day's review is shown
- **THEN** the tasks planned for it and completed are done, and the ones still open are not done

#### Scenario: Never planned
- **WHEN** a task was never planned for the day
- **THEN** it is in neither list

#### Scenario: Completed with its project
- **WHEN** a task is completed along with its project
- **THEN** it counts as done on the day it was planned for

#### Scenario: Reopened
- **WHEN** a done task is reopened
- **THEN** it is no longer done and is planned for its day again

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it is never reviewed

#### Scenario: A series ticked that day
- **WHEN** a task in multiple mode has an entry ticked that day
- **THEN** it is done for the day

### Requirement: Ended blocks
The review SHALL list the blocks of tasks on the day that are over and not ticked: all of them for a day gone by, and
for today those that ended by now, none for a day to come, and no untracked one. Each SHALL have a default outcome, Done
for now for a block of a task in multiple mode and Finished for the block of a standalone task. Closing the review SHALL tick those left ticked, a block unticked in it SHALL
be left as it is and carry over, and Undo SHALL take the ticks back. A block of a task in multiple mode SHALL be ticked with its entry, and confirming a block of a task with a repeat rule
SHALL finish the occurrence that block is for, one for each block, as a task can have several in a day.

#### Scenario: A day gone by
- **WHEN** a day gone by is reviewed
- **THEN** every block of a task that is not ticked is listed

#### Scenario: Today
- **WHEN** today is reviewed
- **THEN** only the blocks that ended by now are listed

#### Scenario: Closing ticks them
- **WHEN** the review is closed with blocks left ticked
- **THEN** they are ticked, and a relaunch keeps that

#### Scenario: Several blocks of a repeating task
- **WHEN** two blocks of a repeating task on one day are confirmed
- **THEN** each is ticked with its own entry, and each finished an occurrence

#### Scenario: An exception
- **WHEN** a block is unticked in the review
- **THEN** it is left as it is and carries over to the day after

#### Scenario: Undo
- **WHEN** closing the review is followed by Undo
- **THEN** the ticks are taken back and the blocks are ended and not ticked
