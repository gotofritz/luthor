# Spec Delta

## REMOVED Requirements

### Requirement: Planning a task for a day
**Reason**: The plan is no longer stored as a day of its own: a task is on a day when an entry or a block says so, so planning
a task is giving an entry a date. The requirement is stated again with the entry in place of the event.
**Migration**: See "Putting a task on a day" and "A task is on a day". `TaskScheduled` and `TaskUnscheduled` replay as
ignored for the current plan, and the migration of `drop-task-mode` has already given every planned task its entry.

## ADDED Requirements

### Requirement: A task is on a day
A task SHALL be on a day when it has an unticked entry dated that day, or an open block that day, and the plan of a day SHALL
be the tasks on it. A task SHALL be on any number of days, and an entry or block no longer open, or of a task that is
completed, dropped or in another context, SHALL put it on none.

#### Scenario: An entry puts a task on a day
- **WHEN** a task has an unticked entry dated a day
- **THEN** it is in the plan of that day

#### Scenario: On several days
- **WHEN** a task has unticked entries dated Monday and Wednesday
- **THEN** it is in the plan of both days

#### Scenario: A ticked entry does not
- **WHEN** the entry dated a day is ticked
- **THEN** the task is not on that day any more

#### Scenario: Completed
- **WHEN** a task is completed or dropped
- **THEN** it is on no day

### Requirement: Putting a task on a day
Planning an open task for a day SHALL give the first unticked entry with no block that is not dated that day that day, or
make a dash dated that day when it has none, and write nothing for a task already on that day. A task that is not open SHALL
be refused, a someday task SHALL have to be promoted first, and a delegated task SHALL be reclaimed first. Moving a task from
a day to another SHALL give the entry dated the first the second; taking it off a day SHALL clear the date of that entry, or
remove it when it is a dash made for the plan.

#### Scenario: Planned
- **WHEN** an open task with no entry is planned for a day
- **THEN** it has a dash dated that day and is in that day's plan

#### Scenario: An entry takes the day
- **WHEN** a task with an unticked, undated entry and no block is planned for a day
- **THEN** that entry is dated that day and no entry is made

#### Scenario: Moved to another day
- **WHEN** a task on a day is planned for another
- **THEN** its entry has the new date and it stays one task

#### Scenario: Same day
- **WHEN** a task already on a day is planned for it
- **THEN** nothing is written

#### Scenario: A someday task
- **WHEN** a someday task is planned
- **THEN** it is refused until it is promoted

#### Scenario: A delegated task
- **WHEN** a delegated task is planned
- **THEN** it is reclaimed first, so planning it takes it back

#### Scenario: Taken off its day
- **WHEN** a task is taken off a day
- **THEN** the dash made for the plan is removed, and any other entry keeps its text with no date

### Requirement: An entry with no block has a stretch
Every unticked entry dated a day that has no block SHALL be drawn on that day's hour grid as a stretch as long as the task's
estimate, whether the task has other blocks that day (ticked or not) or none, and shall give way to a block when one is made for
it. A task with such an entry is in the day's plan, so it SHALL not be a candidate for that day, and a task that has none and
no open block SHALL be.

#### Scenario: Next to done blocks
- **WHEN** a task has two ticked blocks today and an unticked entry dated today with no block
- **THEN** the entry is drawn as a stretch on today's grid and the task is not a candidate for today

#### Scenario: Next to an open block
- **WHEN** a task has an open block today and another unticked entry dated today with no block
- **THEN** both are drawn, the block where it stands and the entry as a stretch

#### Scenario: A block replaces the stretch
- **WHEN** a block is made for the entry
- **THEN** the stretch is gone and the block stands in its place
