# undo-redo Specification

## Purpose

Undo and Redo take back and redo what the user did in this session. They never edit the log: an undo is written as
new events at the end, so other Macs see it like any other change. The user-facing description, with the list of
what Undo covers, is in `docs/user-guide.md`, "Undo and redo".

## Requirements

### Requirement: Undo and redo are new events
Undo SHALL take back the last command of the session and Redo SHALL do it again, each by appending events to the
log and never touching what is written. There SHALL be no limit to how far back Undo goes until the app quits.

#### Scenario: Undo and Redo write new lines
- **WHEN** a task is dropped, undone and redone
- **THEN** the task comes back on Undo and is dropped again on Redo, and the log holds the drop, the undo and the redo

#### Scenario: No limit
- **WHEN** fifty commands are run and undone one by one
- **THEN** each Undo brings back the state before the latest command, back to the capture of the task

#### Scenario: A new command empties Redo
- **WHEN** a command is run after an Undo
- **THEN** there is nothing to redo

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

#### Scenario: A finished occurrence of a repeating task
- **WHEN** finishing an occurrence of a task with a repeat rule is undone
- **THEN** its entry, its due date, its ticked blocks and its day are as before
