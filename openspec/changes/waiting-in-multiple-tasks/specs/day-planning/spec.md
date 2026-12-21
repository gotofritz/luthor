## MODIFIED Requirements

### Requirement: Waiting for someone
Delegating an open task SHALL record who has it, since when and optionally a follow-up date, make the task multiple
if it is not, add a ticked entry "waiting for <name>" with that day and no minutes, take the task off its day and leave
it open; no note SHALL be written. Delegating again to the same person on the same terms SHALL write nothing, to
someone else SHALL replace the first, and a blank name SHALL be refused. A delegated task SHALL not be a candidate
until its follow-up date, or until it is reclaimed when it has none, and the Waiting for list SHALL show who has each
task and since when, the longest wait first, with a follow-up that has come flagged. Reclaiming SHALL end the
delegation, make the task multiple if it is not and add a ticked entry "stopped waiting for <name>" with that day and
no minutes, and completing the task SHALL end the delegation too. Making and ending a wait SHALL be one step to undo,
mode and entry included. The context menu of a task SHALL offer Wait for… while it is not waiting and Stop Waiting
while it is, never both.

#### Scenario: Delegated
- **WHEN** a task is delegated to a person with a follow-up date
- **THEN** it is waiting on them since that day and has left its day

#### Scenario: Delegated while multiple
- **WHEN** a multiple task is delegated
- **THEN** a plain entry "waiting for" the person is added to its entries and no note is

#### Scenario: Reclaimed while multiple
- **WHEN** a multiple task is reclaimed, or planned while it is waiting
- **THEN** a plain entry "stopped waiting for" the person is added to its entries and no note is

#### Scenario: Made multiple while waiting
- **WHEN** a waiting standalone task is made multiple and then reclaimed
- **THEN** its note stays a note and the entry "stopped waiting for" the person is added

#### Scenario: Wait menu while waiting
- **WHEN** the menu of a task is built
- **THEN** it offers Wait for… if the task is not waiting and Stop Waiting if it is, not both

#### Scenario: Delegating makes the task multiple
- **WHEN** a standalone task is delegated
- **THEN** it is multiple, its entries end with a ticked "waiting for" the person on that day with no minutes, and its notes are as they were

#### Scenario: Reclaiming makes the task multiple
- **WHEN** a waiting task that was made standalone is reclaimed, or is planned
- **THEN** it is multiple and its entries end with a ticked "stopped waiting for" the person on that day

#### Scenario: Undoing a wait
- **WHEN** delegating a standalone task is undone
- **THEN** it is standalone again, with no entry and not waiting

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
