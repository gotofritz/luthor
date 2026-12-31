# priorities-estimates Specification

## Purpose

Priority says how much a task matters, an estimate says how long it takes, and both are set on a card, in capture
syntax or by the defaults a project gives (see `projects` and `task-capture`). This spec holds what setting, clearing
and keeping them means, how the Prios view lists tasks by priority, and the estimate scale. The user-facing
description is in `docs/user-guide.md`, "Priorities and estimates" and "Cards".

## Requirements

### Requirement: A priority
A task or project SHALL have no priority or one of Critical, Important, Optional and someday. Setting it SHALL write
one event, the last one SHALL win, clearing it SHALL leave the item with none, and setting what it has, or clearing
what is not set, SHALL write nothing. An item that is not open SHALL be refused. The priority SHALL be kept when the
item is filed in a project, moved to another context or moved with its project.

#### Scenario: Set
- **WHEN** a task is given a priority
- **THEN** one event is written and the task carries it

#### Scenario: The last one wins
- **WHEN** a task is given one priority and then another
- **THEN** it carries the second

#### Scenario: Cleared
- **WHEN** the priority of a task is cleared
- **THEN** the task has none

#### Scenario: Nothing to change
- **WHEN** a task is given the priority it has
- **THEN** nothing is written

#### Scenario: Kept when filed
- **WHEN** a task with a priority is filed in a project
- **THEN** it keeps its priority

#### Scenario: Kept across contexts
- **WHEN** a task with a priority is taken to another context
- **THEN** it keeps its priority

### Requirement: The Prios view lists by priority
The Prios view SHALL list the open tasks of the context with the picked priorities, the most urgent first and in
capture order within one, with no priority coming after every priority. Picking no priority SHALL list nothing, and
a task of another context SHALL never be listed.

#### Scenario: One priority
- **WHEN** one priority is picked
- **THEN** its tasks are listed in capture order

#### Scenario: Several priorities
- **WHEN** several priorities are picked
- **THEN** the most urgent come first, then in capture order

#### Scenario: Tasks with none
- **WHEN** the choice is no priority
- **THEN** the open tasks that have none are listed

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it is never listed

### Requirement: An estimate
A task or project SHALL have no estimate or a number of minutes. Setting it SHALL write one event, the last one SHALL
win, clearing it SHALL leave the item with none, setting what it has or clearing what is not set SHALL write nothing,
and an item that is not open SHALL be refused. The estimate SHALL be kept when the item is filed in a project, moved
to another context or moved with its project.

#### Scenario: Estimate set
- **WHEN** a task is given an estimate
- **THEN** one event is written and the task carries it

#### Scenario: The last estimate wins
- **WHEN** a task is given one estimate and then another
- **THEN** it carries the second

#### Scenario: Estimate cleared
- **WHEN** the estimate of a task is cleared
- **THEN** the task has none

#### Scenario: Same estimate
- **WHEN** a task is given the estimate it has
- **THEN** nothing is written

#### Scenario: Estimate kept across contexts
- **WHEN** a task with an estimate is taken to another context
- **THEN** it keeps its estimate

### Requirement: The estimate slider
The estimate slider SHALL run from 5 minutes at the left end to one week at the right, on a logarithmic scale, so any
value can be picked: positions outside the slider SHALL be held to its ends, each position SHALL give a larger
estimate than the one before, and an estimate SHALL have a position that gives it back. Labels SHALL read as minutes,
hours, days and weeks.

#### Scenario: The ends
- **WHEN** the slider is at its left or right end
- **THEN** the estimate is 5 minutes or one week

#### Scenario: Logarithmic
- **WHEN** the slider is in the middle
- **THEN** the estimate is the geometric mean of the ends

#### Scenario: Every value can be picked
- **WHEN** an estimate is put on the slider and read back
- **THEN** the same estimate comes out, to the step of its size

#### Scenario: Labels
- **WHEN** an estimate is shown
- **THEN** it reads as minutes, hours, days or weeks
