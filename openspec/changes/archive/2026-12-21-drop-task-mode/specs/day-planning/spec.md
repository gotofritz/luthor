# Spec Delta

## MODIFIED Requirements

### Requirement: Waiting for someone
Delegating an open task SHALL record who has it, since when and optionally a follow-up date, add a ticked entry "waiting for <name>" with that day and no minutes, take the task off its day and leave
it open; no note SHALL be written. Delegating again to the same person on the same terms SHALL write nothing, to
someone else SHALL replace the first, and a blank name SHALL be refused. A delegated task SHALL not be a candidate
until its follow-up date, or until it is reclaimed when it has none, and the Waiting for list SHALL show who has each
task and since when, the longest wait first, with a follow-up that has come flagged. Reclaiming SHALL end the
delegation and add a ticked entry "stopped waiting for <name>" with that day and
no minutes, and completing the task SHALL end the delegation too. Making and ending a wait SHALL be one step to undo,
entry included. The context menu of a task SHALL offer Wait for… while it is not waiting and Stop Waiting
while it is, never both.

#### Scenario: Delegated
- **WHEN** a task is delegated to a person with a follow-up date
- **THEN** it is waiting on them since that day and has left its day

#### Scenario: Delegated while multiple
- **WHEN** a task that has entries is delegated
- **THEN** a ticked entry "waiting for" the person is added to its entries and no note is

#### Scenario: Reclaimed while multiple
- **WHEN** a task that has entries is reclaimed, or planned while it is waiting
- **THEN** a ticked entry "stopped waiting for" the person is added to its entries and no note is

#### Scenario: Delegating makes the task multiple
- **WHEN** a task with no entries is delegated
- **THEN** its entries are a ticked "waiting for" the person on that day with no minutes, and its notes are as they were

#### Scenario: Reclaiming makes the task multiple
- **WHEN** a waiting task is reclaimed, or is planned
- **THEN** its entries end with a ticked "stopped waiting for" the person on that day

#### Scenario: Undoing a wait
- **WHEN** delegating a task is undone
- **THEN** it has the entries it had and is not waiting

#### Scenario: Wait menu while waiting
- **WHEN** the menu of a task is built
- **THEN** it offers Wait for… if the task is not waiting and Stop Waiting if it is, not both

#### Scenario: Still open
- **WHEN** a task is delegated
- **THEN** it stays open

#### Scenario: Not scheduled while delegated
- **WHEN** a delegated task is scheduled
- **THEN** it is reclaimed first

#### Scenario: Back on the follow-up date
- **WHEN** the follow-up date of a delegated task comes
- **THEN** it is a candidate again, and until then it waits

#### Scenario: No follow-up
- **WHEN** a task is delegated with no follow-up date
- **THEN** it stays out of the candidates until it is reclaimed

#### Scenario: Waiting for lists who and since when
- **WHEN** the Waiting for list is shown
- **THEN** each task shows who has it and since when, the longest wait first

#### Scenario: Reclaimed
- **WHEN** a delegated task is reclaimed
- **THEN** the delegation ends and the task is a candidate again, nothing completed or dropped

#### Scenario: A blank name
- **WHEN** a task is delegated to a blank name
- **THEN** nothing is delegated

### Requirement: The candidates
The candidates for a day SHALL be the clarified open tasks of the context that are not already in the day's plan, the
most urgent first. A task still in the Inbox, a someday task SHALL not be
candidates, nor SHALL a task of another context or a project itself, and only the next actions of a sequential
project SHALL be. A task planned for another day SHALL be a candidate, after all the others however high its priority,
to pull forward, and on its own day it SHALL be in the plan instead.

#### Scenario: Clarified tasks
- **WHEN** a day's candidates are listed
- **THEN** the clarified open tasks are there, the most urgent first

#### Scenario: The Inbox
- **WHEN** a task is still in the Inbox
- **THEN** it is not a candidate until it is clarified

#### Scenario: Already planned
- **WHEN** a task is in the day's plan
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

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it never shows

## ADDED Requirements

### Requirement: A planned day is an entry
A task planned for a day SHALL have an unticked entry with that date and no block, a dash made for it when it has none, so
the Entries list says when the task is planned, and the card SHALL have no Planned for field. The next entry of a task with
a repeat rule SHALL be that entry.

#### Scenario: Planning makes an entry
- **WHEN** a task with no entries is planned for a day
- **THEN** it has an unticked entry dated that day with no block, and the card has no Planned for field

#### Scenario: An entry that is there is used
- **WHEN** a task with an unticked, undated entry with no block is planned for a day
- **THEN** that entry is given the day and no new one is made

### Requirement: The plan and its entry stay in step
Planning a task, moving it to another day and taking it off its day SHALL keep its planned entry in step, taking it off a
day removing a dash made for it and clearing the date of any other entry. Changing the date of that entry SHALL plan the
task for the new date.

#### Scenario: Moving the plan moves the entry
- **WHEN** a planned task is planned for another day
- **THEN** its entry has the new date

#### Scenario: Taking it off the day
- **WHEN** a task is taken off its day
- **THEN** the dash made for the plan goes, and any other entry keeps its text with no date

#### Scenario: The entry plans the task
- **WHEN** the date of such an entry is changed
- **THEN** the task is planned for that date
