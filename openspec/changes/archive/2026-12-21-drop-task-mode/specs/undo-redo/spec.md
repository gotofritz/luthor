# Spec Delta

## MODIFIED Requirements

### Requirement: What a command undoes
A command that can be undone SHALL be taken back by events that put the state before it back, and Undo then Redo
SHALL give the state after the command again. A command that has no way to be taken back SHALL be listed on purpose,
and the app SHALL NOT offer Undo for it.

#### Scenario: Every command round-trips
- **WHEN** any command that can be undone is undone and then redone
- **THEN** the state is the one before after the Undo, and the one after the command after the Redo

#### Scenario: No way back
- **WHEN** a command has no inverse
- **THEN** it is not recorded for Undo

#### Scenario: Completion is undone by reopening
- **WHEN** a completed task is undone
- **THEN** the task is reopened

#### Scenario: A dropped task keeps its day
- **WHEN** dropping a task planned for a day is undone
- **THEN** it is planned for that day again

#### Scenario: A capture is undone by deleting
- **WHEN** capturing a task is undone
- **THEN** the task is deleted, and Redo does not bring it back

#### Scenario: A finished occurrence of a series
- **WHEN** finishing an occurrence of a task with a repeat rule is undone
- **THEN** its entry, its due date, its ticked blocks and its day are as before
