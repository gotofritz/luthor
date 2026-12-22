# Spec Delta

## MODIFIED Requirements

### Requirement: Planning a task for a day
Planning an open task for a day SHALL give an entry of the task that date: the first unticked entry with no block that is not
dated that day, or a dash made for it when there is none (and none is made when an open block already stands for the task that
day), and SHALL write nothing for a task already on that day. A task that is not open SHALL be refused, a someday task SHALL
have to be promoted first, and a delegated task SHALL be reclaimed first, so planning it takes it back. Moving a task from a day
to another SHALL give the entry dated the first the second, and take its blocks of the first along; taking a task off a day SHALL
remove the dash made for the plan, or clear the date of any other entry, and take its blocks there off. A task SHALL have no
planned day of its own: no event stores one, and `TaskScheduled` and `TaskUnscheduled` of an old log plan nothing. Completing,
dropping or taking a task to another context SHALL put it on no day.

#### Scenario: Planned
- **WHEN** an open task with no entry is planned for a day
- **THEN** it has a dash dated that day and is in that day's plan

#### Scenario: An entry takes the day
- **WHEN** a task with an unticked, undated entry and no block is planned for a day
- **THEN** that entry is dated that day and no entry is made

#### Scenario: Moved to another day
- **WHEN** a planned task is planned for another day
- **THEN** its entry has the new date and it stays one task

#### Scenario: Same day
- **WHEN** a task is planned for a day it is already on
- **THEN** nothing is written

#### Scenario: A someday task
- **WHEN** a someday task is planned
- **THEN** it is refused until it is promoted

#### Scenario: A delegated task
- **WHEN** a delegated task is planned
- **THEN** it is reclaimed first, so planning it takes it back

#### Scenario: Taken off its day
- **WHEN** a planned task is taken off its day
- **THEN** the dash made for the plan is removed, any other entry keeps its text with no date, and the task is on no day

#### Scenario: Completed
- **WHEN** a planned task is completed
- **THEN** it is on no day, and the review of the day it was planned for still lists it

## REMOVED Requirements

### Requirement: A planned day is an entry
**Reason**: There is no planned day to be an entry: the entries' dates are the plan.
**Migration**: See "A task is on a day" and "Planning a task for a day".

### Requirement: The plan and its entry stay in step
**Reason**: With one source there is nothing to keep in step: planning, moving and taking a task off a day change its
entries, and changing an entry's date changes the plan.
**Migration**: See "Planning a task for a day" and "A task is on a day".

## ADDED Requirements

### Requirement: A task is on a day
A task SHALL be on a day when it has an unticked entry dated that day or an open block that day, and the plan of a day SHALL
be the tasks on it. A task SHALL be on any number of days. Changing the date of an entry SHALL change the days the task is on,
and an entry or block that is ticked, or of a task that is completed, dropped, delegated or in another context, SHALL put it
on no day.

#### Scenario: An entry puts a task on a day
- **WHEN** a task has an unticked entry dated a day
- **THEN** it is in the plan of that day

#### Scenario: On several days
- **WHEN** a task has unticked entries dated Monday and Wednesday
- **THEN** it is in the plan of both days

#### Scenario: A ticked entry does not
- **WHEN** the only entry dated a day is ticked
- **THEN** the task is not on that day any more

#### Scenario: The entry plans the task
- **WHEN** the date of an unticked entry is changed
- **THEN** the task is on the new date and no longer on the old one

#### Scenario: A completed task is on no day
- **WHEN** a task is completed or dropped
- **THEN** it is on no day

### Requirement: An entry with no block has a stretch
Every unticked entry dated a day that has no block SHALL be drawn on that day's hour grid as a stretch as long as the task's
estimate, whether the task has other blocks that day (ticked or not) or none, and SHALL give way to a block when one is made for
it. A task with such an entry is on the day, so it SHALL not be a candidate for it, and a task whose entries are dated other
days SHALL be a candidate.

#### Scenario: Next to done blocks
- **WHEN** a task has two ticked blocks today and an unticked entry dated today with no block
- **THEN** the entry is drawn as a stretch on today's grid and the task is not a candidate for today

#### Scenario: Next to an open block
- **WHEN** a task has an open block today and another unticked entry dated today with no block
- **THEN** both are drawn, the block where it stands and the entry as a stretch

#### Scenario: A block replaces the stretch
- **WHEN** a block is made for the entry
- **THEN** the stretch is gone and the block stands in its place

#### Scenario: An entry of another day is no stretch
- **WHEN** a task has an unticked entry dated tomorrow and none today
- **THEN** nothing is drawn for it today, it is a candidate today and its stretch is on tomorrow's grid
