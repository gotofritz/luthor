# Spec Delta

## MODIFIED Requirements

### Requirement: The candidates
The candidates for a day SHALL be the clarified open tasks of the context that are not already in the day's plan, the
most urgent first. A task still in the Inbox, a someday task SHALL not be
candidates, nor SHALL a task of another context or a project itself, and only the next actions of a sequential
project SHALL be. A task planned for another day SHALL be a candidate, after all the others however high its priority,
to pull forward, and on its own day it SHALL be in the plan instead. A task in the day's plan whose blocks that day are all
ticked, and that has an entry dated that day which is not ticked and has no block, SHALL also be a candidate, so the work still
to do on the day can be given a block.

#### Scenario: Clarified tasks
- **WHEN** a day's candidates are listed
- **THEN** the clarified open tasks are there, the most urgent first

#### Scenario: The Inbox
- **WHEN** a task is still in the Inbox
- **THEN** it is not a candidate until it is clarified

#### Scenario: Already planned
- **WHEN** a task is in the day's plan and has no entry dated that day still to do
- **THEN** it is not a candidate

#### Scenario: A someday task is no candidate
- **WHEN** a task has the someday priority
- **THEN** it is not a candidate

#### Scenario: A sequential project
- **WHEN** a sequential project holds several tasks
- **THEN** only its next action is a candidate

#### Scenario: Planned for another day
- **WHEN** a task is planned for another day
- **THEN** it is a candidate at the bottom, to pull forward

#### Scenario: Work still to do
- **WHEN** a task's blocks today are all ticked and it has an entry dated today that is not ticked and has no block
- **THEN** it is a candidate as well as in the day's plan

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it never shows
