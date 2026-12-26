# Spec Delta

## MODIFIED Requirements

### Requirement: Planning a task for a day
Planning an open task for a day SHALL give an entry of the task that date: the first unticked entry with no block that is not
dated that day, or a dash made for it when there is none (and none is made when an open block already stands for the task that
day), and SHALL write nothing for a task already on that day. A task that is not open SHALL be refused, a someday task SHALL
be promoted to no priority first, and a delegated task SHALL be reclaimed first, so planning it takes it back. Moving a task from a day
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
- **THEN** it has no priority and is in that day's plan

#### Scenario: A someday task is promoted in one step
- **WHEN** a someday task is planned and the planning is undone
- **THEN** it is off the day and has the someday priority again

#### Scenario: A delegated task
- **WHEN** a delegated task is planned
- **THEN** it is reclaimed first, so planning it takes it back

#### Scenario: Taken off its day
- **WHEN** a planned task is taken off its day
- **THEN** the dash made for the plan is removed, any other entry keeps its text with no date, and the task is on no day

#### Scenario: Completed
- **WHEN** a planned task is completed
- **THEN** it is on no day, and the review of the day it was planned for still lists it

### Requirement: Someday, drop and defer
Sending a task to someday SHALL take it off its day and give it the someday priority, so it leaves the plan and becomes
a candidate again, last. Dropping a task SHALL take it out of every list, its project too, and forget its day. Deferring a
task to tomorrow SHALL move the same task to the day after the one shown, duplicating nothing.

#### Scenario: Someday
- **WHEN** a planned task is sent to someday
- **THEN** it is off its day, has the someday priority and is a candidate, last

#### Scenario: Dropped
- **WHEN** a task is dropped
- **THEN** it is in no list, and its day is forgotten

#### Scenario: Deferred
- **WHEN** a planned task is deferred
- **THEN** the same task is planned for the next day, and nothing is duplicated

## ADDED Requirements

### Requirement: The candidates for a day
The candidates for a day SHALL be the clarified open tasks of the context that are not already in the day's plan, the
most urgent first. A task still in the Inbox SHALL not be a candidate, nor SHALL a task of another context or a project
itself, and only the next actions of a sequential project SHALL be. A someday task SHALL be a candidate on the same
terms as a task with no priority, after all the others. A task planned for another day SHALL be a candidate, after all
the others however high its priority, to pull forward, and on its own day it SHALL be in the plan instead.

#### Scenario: Clarified tasks
- **WHEN** a day's candidates are listed
- **THEN** the clarified open tasks are there, the most urgent first

#### Scenario: The Inbox
- **WHEN** a task is still in the Inbox
- **THEN** it is not a candidate until it is clarified

#### Scenario: Already planned
- **WHEN** a task is in the day's plan
- **THEN** it is not a candidate

#### Scenario: A someday task is a candidate
- **WHEN** a clarified task has the someday priority
- **THEN** it is a candidate, after every task with another priority

#### Scenario: A sequential project
- **WHEN** a sequential project holds several tasks
- **THEN** only its next action is a candidate

#### Scenario: A someday task in a project
- **WHEN** a someday task is the next action of its project but for its priority
- **THEN** it is a candidate, and a task a sequential project holds back is not

#### Scenario: Planned for another day
- **WHEN** a task is planned for another day
- **THEN** it is a candidate at the bottom, to pull forward

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it never shows

## REMOVED Requirements

### Requirement: The candidates
**Reason**: A someday task is now a candidate, so the requirement and its scenario "A someday task is no candidate" cannot stay as written; "The candidates for a day" replaces it with the rest unchanged.
**Migration**: See "The candidates for a day" in this change; the tests of the removed scenario are replaced by those of "A someday task is a candidate".
