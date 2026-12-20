# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: A task that repeats is a series`
- TO: `### Requirement: A task that repeats is in multiple mode`

- FROM: `### Requirement: Finishing an occurrence of a series`
- TO: `### Requirement: Finishing an occurrence`

- FROM: `### Requirement: Giving a series up`
- TO: `### Requirement: Giving a repeating task up`

## MODIFIED Requirements

### Requirement: A task that repeats is in multiple mode
A task that has a repeat rule SHALL be a task in multiple mode. Giving a task a repeat SHALL make it one or keep it one,
and stopping the repeat of a task that was standalone SHALL make it an ordinary task again.

#### Scenario: A repeat makes a series
- **WHEN** a standalone task is given a repeat
- **THEN** it shows as a task in multiple mode, and as a standalone task again when the repeat is stopped

#### Scenario: Steps given a repeat
- **WHEN** a task in multiple mode is given a repeat
- **THEN** it stays in multiple mode

#### Scenario: Another mode stops the repeat
- **WHEN** standalone is chosen for a task that has a rule
- **THEN** the rule is stopped in the same command

### Requirement: Finishing an occurrence
Finishing an occurrence of a task in multiple mode SHALL log an entry in its History (ticked, "Done", with the day) and leave the
task open in its project, so every view shows one row, and SHALL NOT complete it or make a copy. Finishing it again
SHALL add another entry, in order. The entry SHALL carry the start and length of the task's block, or else
the time it was done and no length. An occurrence belongs to a time, not only to a day, so a task SHALL have several
on one day, and ticking a block of a task with a repeat rule SHALL finish the occurrence that block is for.

#### Scenario: An entry is logged and the task stays open
- **WHEN** an occurrence of a task in multiple mode is finished
- **THEN** its History holds an entry "Done" with the day and the task is still open, with no copy

#### Scenario: Finished again
- **WHEN** a task in multiple mode is finished a second time
- **THEN** its History holds a second entry after the first

#### Scenario: Several in a day
- **WHEN** two blocks of a task with a repeat rule on one day are ticked
- **THEN** each has its own entry, with its own start and length, and the due date has moved on for each

#### Scenario: Done with a block
- **WHEN** an occurrence is finished while the task has a block that day
- **THEN** the entry has that block's start and length

#### Scenario: Done with no block
- **WHEN** an occurrence is finished while the task has no block that day
- **THEN** the entry has the time it was done and no length

### Requirement: Finishing moves the due date on
Finishing an occurrence of a task with a rule SHALL move its due date on by the rule, keeping whether it is a
hard deadline or a target, and its time. A task that is finished late SHALL count the next due date from today. A
rule counted from the day it is done SHALL give a due date to a task that has none.

#### Scenario: The due date moves on
- **WHEN** a weekly task with a hard due date on a Monday, at 10:00, is finished that Monday
- **THEN** its due date is the next Monday, still hard and at 10:00

#### Scenario: Finished late
- **WHEN** a weekly task due on a Monday is finished two weeks later
- **THEN** its next due date is the first Monday after the day it was finished, not the one after the old due date

#### Scenario: Counted from completion with no due date
- **WHEN** a task repeating every month from the day it is done, with no due date, is finished
- **THEN** it has a due date a month later

### Requirement: Giving a repeating task up
Drop Task and Send to Someday SHALL end a repeating task: dropping writes no next task, and sending it to someday clears
the rule. Skip is the way to pass over one occurrence.

#### Scenario: Dropped
- **WHEN** a task that repeats is dropped
- **THEN** only the drop is written and no next occurrence is made

#### Scenario: Sent to someday
- **WHEN** a task that repeats is sent to someday
- **THEN** its rule is cleared
