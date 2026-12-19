# due-and-start-dates Specification

## Purpose

A due date says when something must be done, and a start date says when it may be started. Neither plans the task for
a day: both only change whether and how high a task is offered as a candidate for Today. This spec holds what the two
dates are, and how a due date ranks candidates. Planning itself is in `day-planning`. The user-facing description is
in `docs/guide.md`, "Cards" and "Today".

## Requirements

### Requirement: A due date
A task or project SHALL have no due date or a day that is either a hard deadline or a target date, optionally with a
time of day. Setting it SHALL write one event, setting it again SHALL replace it, clearing it SHALL remove it, and
setting what the item has, or clearing what is not set, SHALL write nothing. Changing only whether it is hard SHALL be
a change. An item that is not open SHALL be refused, and reopening a completed item SHALL bring its due date back. A
due date SHALL never plan the task for a day.

#### Scenario: A hard deadline
- **WHEN** a task is given a due date as a hard deadline
- **THEN** it has a hard deadline on that day

#### Scenario: A target date
- **WHEN** a task is given a due date as a target
- **THEN** it has a target date on that day

#### Scenario: Replaced and cleared
- **WHEN** a task's due date is set again and then cleared
- **THEN** the second replaces the first, and clearing leaves the task with none

#### Scenario: Nothing to change
- **WHEN** a task is given the due date it has
- **THEN** nothing is written

#### Scenario: Never planned by a due date
- **WHEN** a task is given a due date
- **THEN** it is planned for no day

#### Scenario: Kept through completion
- **WHEN** a task with a due date is completed and reopened
- **THEN** its due date is back

### Requirement: A time of day on a due date
A due date MAY carry a time of day, a minute inside the day, which needs a due date. A due date with no time SHALL
count as due at 09:00. Moving the date SHALL keep the time and the kind of due date, and clearing the date SHALL
clear the time.

#### Scenario: A time is kept with the date
- **WHEN** a task is due at 14:30 on a day
- **THEN** it reads back with that day and time, and a due date with no time reads as 09:00

#### Scenario: A time needs a date
- **WHEN** a time is set on a task with no due date, or one outside the day
- **THEN** the time is refused

#### Scenario: Moving the date
- **WHEN** the due date of a task due at 14:30 is moved to another day
- **THEN** it is still due at 14:30, of the same kind

#### Scenario: Surviving a relaunch
- **WHEN** a task is due at 14:30 and planned at 10:00 and the app is relaunched
- **THEN** both times are still there

### Requirement: A start date
A start date SHALL mean a task is no candidate for Today before that day, and is one on that day and after it.
Clearing it SHALL make the task a candidate again at once. A task already planned for a day SHALL stay on that day's
plan, and the tasks of a project held back SHALL wait with it. A copy of a task SHALL keep the start date, and
setting the date the task has SHALL write nothing.

#### Scenario: Not before its day
- **WHEN** a task has a start date in the future
- **THEN** it is no candidate before that day

#### Scenario: On its day
- **WHEN** the day of the start date comes
- **THEN** the task is a candidate

#### Scenario: Cleared
- **WHEN** the start date is cleared
- **THEN** the task is a candidate again, and undo holds it back again

#### Scenario: Already planned
- **WHEN** a task already planned for a day is given a later start date
- **THEN** it stays on the plan

#### Scenario: A project held back
- **WHEN** a project has a start date in the future
- **THEN** its tasks wait with it

### Requirement: A deadline ranks the candidates
Among the candidates for a day, a task with a hard deadline that is due or overdue SHALL come ahead of its priority
peers, an earlier deadline before a later one and, on the same day, an earlier time first (a task with no time
counting as 09:00). A time SHALL never beat a day, and SHALL NOT pass a higher priority due the same number of days
off. A deadline far off SHALL rank below nearer, or undated, tasks of a lower priority, and a target date SHALL rank
like a deadline, its entry saying it is a target. A deadline SHALL never plan the task by itself, an unclarified task
SHALL be offered too, so a deadline is not missed, and a someday task SHALL not be offered.

#### Scenario: Ahead of its peers
- **WHEN** a task has a hard deadline that is due
- **THEN** it comes ahead of its priority peers among the candidates

#### Scenario: Overdue
- **WHEN** a task's hard deadline is past
- **THEN** it comes ahead of its priority peers too

#### Scenario: The earlier deadline first
- **WHEN** two tasks have deadlines on different days
- **THEN** the earlier deadline comes first

#### Scenario: The earlier time first
- **WHEN** two tasks are due the same day at different times
- **THEN** the earlier time comes first, whatever their capture order

#### Scenario: A time never beats a day
- **WHEN** one task is due a day earlier but later in the day
- **THEN** it still comes first

#### Scenario: A far deadline
- **WHEN** a critical task is due in six months
- **THEN** it ranks below a nearer important one

#### Scenario: A target date ranks like a deadline
- **WHEN** a task has a target date
- **THEN** it ranks like a deadline, and its entry says it is a target

#### Scenario: Someday is not offered
- **WHEN** a someday task has a deadline
- **THEN** it is not offered

#### Scenario: Never planned by a deadline
- **WHEN** a task has a deadline
- **THEN** it is a candidate, not planned

### Requirement: A project's due date
A project's due date SHALL count as its tasks': a task with none of its own SHALL be due when the nearest project above
it with one is, as set there, and a task with its own SHALL keep it. A hard deadline or a target date on the project
SHALL rank its tasks like their own. Only tasks SHALL be candidates, never the project, and the calendar SHALL mark the
project's due date once, on its day.

#### Scenario: A task inherits it
- **WHEN** a project has a due date and a task in it has none
- **THEN** the task is due when the project is

#### Scenario: A task keeps its own
- **WHEN** a task has a due date of its own
- **THEN** it keeps it

#### Scenario: The nearest project decides
- **WHEN** nested projects both have a due date
- **THEN** the nearest one above the task decides

#### Scenario: The project's deadline ranks its tasks
- **WHEN** a project has a hard deadline that is due
- **THEN** its tasks rank ahead of their priority peers

#### Scenario: Never a candidate itself
- **WHEN** a project has a due date
- **THEN** only its tasks are candidates
