# daily-review Specification

## Purpose

The review looks back on one day of a context: what was done and what was not, the time it took, and a decision for
every task left over. Nothing is carried over by itself. This spec holds what the review lists and counts, how time is
logged, what leftovers are, and what closing a review does. The user-facing description is in `docs/guide.md`,
"Review". The events are `TaskTimeLogged`, `UnplannedTimeLogged` and `DayReviewed`.

## Requirements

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

### Requirement: Minutes planned and logged
Planned minutes SHALL use the estimate the task had when it was planned, or the default estimate for a task without one,
and a task planned with no estimate SHALL stay unestimated however it is estimated later. Logged minutes SHALL add up
over the tasks of the day, with unplanned minutes apart. The minutes of the entries ticked on a day SHALL count as
logged for it and add to typed ones, an entry not ticked SHALL count for nothing, and typing the day's total SHALL write
only what the entries do not already hold.

#### Scenario: The estimate or the default
- **WHEN** a day has a task with an estimate and one without
- **THEN** planned minutes use the estimate, and the default for the other

#### Scenario: The original estimate
- **WHEN** a task is estimated again after it was planned
- **THEN** the review counts the estimate it had when it was planned and also has the length it has now

#### Scenario: Logged minutes add up
- **WHEN** time is logged for several tasks and as unplanned
- **THEN** the logged minutes add up, with the unplanned ones apart

#### Scenario: Entries count as logged
- **WHEN** entries are ticked on a day
- **THEN** their minutes count as logged for it

### Requirement: Logging time
Logging minutes for a task on a day SHALL write one event, replace the day's minutes, never add up behind the user's
back, and be allowed for a completed task and a day that is over. Logging the minutes the day already has, or clearing
time never logged, SHALL write nothing, and zero or negative minutes SHALL clear the day's time. A task that does not
exist or was dropped SHALL be refused. Each day SHALL keep its own minutes. Unplanned minutes SHALL belong to one context
and one day, and a context that does not exist SHALL be refused.

#### Scenario: Logged
- **WHEN** minutes are logged for a task on a day
- **THEN** one event is written and the task has those minutes for that day

#### Scenario: Logged again
- **WHEN** minutes are logged again for the same day
- **THEN** they replace the first, and nothing is added up

#### Scenario: Cleared
- **WHEN** zero minutes are logged
- **THEN** the day's time is cleared

#### Scenario: A day that is over
- **WHEN** time is logged for a day that is over
- **THEN** it lands on that day

#### Scenario: Unplanned time
- **WHEN** unplanned minutes are logged
- **THEN** they land on the current context and the day shown

### Requirement: Estimate history
A task with an estimate and logged time SHALL show what it was estimated and what it took over all days, a project the
sum over its tasks and sub-projects that have both. A day's time that is changed or cleared SHALL be counted as it last
stood, a deleted task SHALL leave no logged time, and the history SHALL never be applied: the estimate stays what the
user set.

#### Scenario: Estimated against took
- **WHEN** a task has an estimate and logged time over several days
- **THEN** it shows the estimate against the total logged

#### Scenario: No history
- **WHEN** a task has no estimate or no logged time
- **THEN** it has no history

#### Scenario: A project adds up
- **WHEN** a project has tasks with both an estimate and logged time
- **THEN** it shows their sums

#### Scenario: Never applied
- **WHEN** a task took longer than estimated
- **THEN** its estimate is not changed

### Requirement: Leftovers
Open tasks planned for a day before today SHALL be left over, oldest day first and in suggested order within a day, each
saying where it was left from and counting at its estimate. Tasks planned for today or later, and completed, dropped and
delegated tasks, SHALL not be left over, nor those of another context, and a left over task SHALL not also be a
candidate. Deciding a task SHALL take it out of the leftovers, and nothing SHALL be carried over by itself.

#### Scenario: Left over
- **WHEN** open tasks are planned for days before today
- **THEN** they are left over, oldest day first

#### Scenario: Not left over
- **WHEN** a task is planned for today, completed, dropped or delegated
- **THEN** it is not left over

#### Scenario: Not a candidate too
- **WHEN** a task is left over
- **THEN** it is not also a candidate

#### Scenario: Decided
- **WHEN** a left over task is decided
- **THEN** it leaves the leftovers

#### Scenario: Nothing by itself
- **WHEN** a day is not reviewed
- **THEN** its leftovers wait as they are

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

### Requirement: Deciding
Each task not done SHALL get a decision, with the task selected or from its context menu: defer to tomorrow, another
day, remove from plan, wait for someone, send to someday or drop. A decided task SHALL leave the day, and the one that
takes its place SHALL be selected. Deferring SHALL plan the same task for the day after the one reviewed, duplicating
nothing, and removing from plan SHALL make it a candidate again.

#### Scenario: A task is decided on
- **WHEN** a task not done is decided
- **THEN** it leaves the review and the next one is selected

#### Scenario: Deferred
- **WHEN** a task of the review is deferred
- **THEN** it is planned for the day after the one reviewed, and nothing is duplicated

#### Scenario: Back to the list
- **WHEN** a task is removed from the plan
- **THEN** it is a candidate again

### Requirement: Closing the review
Reviewing a day SHALL write one event with a one-line note: line breaks and runs of spaces become one space and a
blank note is no note. A day can be reviewed with no note, a day nobody reviewed has no note, reviewing it again with
another note replaces it and with the same note writes nothing. A review belongs to one context and one day.

#### Scenario: Reviewed with a note
- **WHEN** a day is reviewed with a note
- **THEN** it is reviewed, with its note, and stays so after a relaunch

#### Scenario: A one-line note
- **WHEN** the note has line breaks and runs of spaces
- **THEN** they become one space

#### Scenario: Reviewed again
- **WHEN** a reviewed day is reviewed with another note
- **THEN** the note is replaced

#### Scenario: Not reviewed
- **WHEN** a day was never reviewed
- **THEN** it is not reviewed and has no note
