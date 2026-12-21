## MODIFIED Requirements

### Requirement: Waiting for someone
Delegating an open task SHALL record who has it, since when and optionally a follow-up date, add a dated line to its
history, take the task off its day and leave it open. The line SHALL be a note ("2026-12-11 waiting for Sam") on a
standalone task and a plain entry with the same text, at the end of its entries, on a multiple task. Delegating again
to the same person on the same terms SHALL write nothing, to someone else SHALL replace the first, and a blank name
SHALL be refused. A delegated task SHALL not be a candidate until its follow-up date, or until it is reclaimed when it
has none, and the Waiting for list SHALL show who has each task and since when, the longest wait first, with a
follow-up that has come flagged. Reclaiming SHALL end the delegation with a dated line of the same kind ("2026-12-11
stopped waiting for Sam"), and completing the task SHALL end it too. Making a waiting task multiple SHALL leave what
it already holds as it is. The context menu of a task SHALL offer Wait for… while it is not waiting and Stop Waiting
while it is, never both.

#### Scenario: Delegated
- **WHEN** a task is delegated to a person with a follow-up date
- **THEN** it is waiting on them since that day, with a note, and has left its day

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
