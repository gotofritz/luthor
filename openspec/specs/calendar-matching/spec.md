# calendar-matching Specification

## Purpose

An imported calendar event can be matched to a task, so the event shows the task it is for. A match is a fact of the log
and never creates a task. This spec holds how matches are made, kept, ended and shown. The user-facing description is in
`docs/user-guide.md`, "Importing a calendar" and Today.

## Requirements

### Requirement: Matching an event to a task
An event SHALL know its task, matching it again to another task SHALL change the match, and unmatching it SHALL leave it as
an event of its own, unmatching twice changing nothing more. An occurrence of a repeating event SHALL be matched on its own.
Importing the event again SHALL keep its match, and a task completed after the match SHALL stay matched. The events matched
to a task SHALL be listed.

#### Scenario: The event knows its task
- **WHEN** an event is matched
- **THEN** it knows its task

#### Scenario: Matching again
- **WHEN** an event is matched to another task
- **THEN** the match changes

#### Scenario: Unmatching
- **WHEN** an event is unmatched
- **THEN** it is an event of its own, and unmatching it twice changes nothing more

#### Scenario: Occurrences apart
- **WHEN** an occurrence of a repeating event is matched
- **THEN** it is matched on its own

#### Scenario: Importing again keeps the match
- **WHEN** the event is imported again
- **THEN** it keeps its match

#### Scenario: A completed task
- **WHEN** a matched task is completed
- **THEN** it stays matched

#### Scenario: The events of a task
- **WHEN** the events matched to a task are asked for
- **THEN** they are listed

### Requirement: What a match goes with
Removing the event, deleting the task or deleting the context SHALL take the match away. A match to a task that does not
exist, or for an event not held, SHALL be set aside.

#### Scenario: A match goes with what it links
- **WHEN** the event is removed, the task deleted or the context deleted
- **THEN** the match goes

#### Scenario: Unknown ends
- **WHEN** a match names a task that does not exist or an event not held
- **THEN** it is set aside

### Requirement: Matching as a command
Matching SHALL write one event and the state SHALL show it, and matching to the task the event already has SHALL write
nothing. An event that is not held, or a task that does not exist, SHALL be refused. Unmatching SHALL write one event, and
nothing for an event that is not matched. Undoing a match SHALL unmatch the event and redo SHALL match it again, undoing a
rematch putting the earlier task back and undoing an unmatch putting the match back.

#### Scenario: Matching writes an event
- **WHEN** an event is matched
- **THEN** one event is written, and the state shows it

#### Scenario: The same task
- **WHEN** an event is matched to the task it already has
- **THEN** nothing is written

#### Scenario: Unknown ends are refused
- **WHEN** an event is not held or a task does not exist
- **THEN** matching is refused

#### Scenario: Unmatching writes an event
- **WHEN** an event is unmatched
- **THEN** one event is written, and nothing for an event that is not matched

#### Scenario: Undoing a match
- **WHEN** a match is undone
- **THEN** the event is unmatched, and redo matches it again

#### Scenario: Undoing changes
- **WHEN** a rematch or an unmatch is undone
- **THEN** the earlier task or the match is put back

### Requirement: Matching in the window
An event SHALL show the task it is matched to, and unmatching SHALL return it to an external commitment. The candidates SHALL
be the open tasks of the context, narrowed by what is typed. Undo SHALL take a match back and redo SHALL match again, and a
task completed after the match SHALL stay matched. A match SHALL be kept after a re-import and a relaunch until it is
unmatched, and matching SHALL never create a task.

#### Scenario: The event shows its task
- **WHEN** an event is matched
- **THEN** it shows the task

#### Scenario: Unmatching in the window
- **WHEN** an event is unmatched
- **THEN** it returns to an external commitment

#### Scenario: Candidates
- **WHEN** a task is looked for
- **THEN** the candidates are the open tasks of this context, narrowed by what is typed

#### Scenario: Undo and redo
- **WHEN** a match is undone and redone
- **THEN** it is taken back and made again

#### Scenario: A task's life after the match
- **WHEN** a matched task is completed
- **THEN** it stays matched

#### Scenario: Match, keep, unmatch
- **WHEN** an event is matched
- **THEN** it keeps the match after a re-import and a relaunch, until unmatched

#### Scenario: No task created
- **WHEN** an event is matched
- **THEN** no task is created
