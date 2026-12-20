## ADDED Requirements

### Requirement: A repeating task is planned
A task in multiple mode with a repeat rule SHALL always be planned for a day, and that day SHALL be the date of its next
unticked entry, which is its due date. Taking the planned date off SHALL take the recurring date off too: the next entry
keeps no date and the rule stays, so the task is a candidate by its rule again. A multiple task with no repeat rule
SHALL be planned only by hand.

#### Scenario: A repeating task is planned for its next entry
- **WHEN** a repeat is set on a multiple task with a due date
- **THEN** it is planned for the date of its next unticked entry

#### Scenario: Unplanning takes the recurring date off
- **WHEN** the planned date of a repeating task is taken off
- **THEN** its next entry has no date, its due date is taken off and the rule stays

#### Scenario: An ad hoc task is not planned by itself
- **WHEN** a multiple task with no repeat rule is finished
- **THEN** it is planned for no day

### Requirement: Converting to multiple keeps the task as its first entry
Converting a standalone task to multiple mode SHALL create its History with what the standalone task was as the first
entry: ticked, with its day, if the task was done, and none if it was open.

#### Scenario: A done standalone task becomes the first entry
- **WHEN** a standalone task that was ticked done on a day is converted to multiple
- **THEN** its History starts with an entry ticked on that day

#### Scenario: An open standalone task adds no entry
- **WHEN** an open standalone task is converted to multiple
- **THEN** its History is empty

## MODIFIED Requirements

### Requirement: Finishing and the day's plan
Finishing an occurrence SHALL tick the block that is its own on that day, the first one not ticked, which stays on the
calendar as done, and SHALL leave the task's other blocks alone. A task with a repeat rule SHALL be planned for the date
of its next unticked entry afterwards, whatever day it was planned for before, and a task with no repeat rule SHALL be
planned for no day.

#### Scenario: Blocks of the day stay, ticked
- **WHEN** a repeating task with two blocks today and one on a later day is finished today
- **THEN** the first block today is ticked, and the second and the later one are not

#### Scenario: Planned for today
- **WHEN** a repeating task planned for today is finished
- **THEN** it is planned for the date of its next entry

#### Scenario: Planned for an earlier day
- **WHEN** a repeating task left over from an earlier day is finished
- **THEN** it is planned for the date of its next entry

#### Scenario: Planned for a later day
- **WHEN** a repeating task planned for a later day is finished
- **THEN** it is planned for the date of its next entry

#### Scenario: No recurring date
- **WHEN** a multiple task with no repeat rule is finished
- **THEN** it is planned for no day

### Requirement: Skipping an occurrence
Skip This One SHALL move the next entry to the date the rule gives after it, plan the task for that date, take its blocks
off the day, and log nothing, because the occurrence was not done. A task with no rule SHALL have nothing to skip.

#### Scenario: Skipped, the due date moves on
- **WHEN** an occurrence of a repeating task is skipped
- **THEN** its due date moves on by the rule, no entry is logged and the task stays open

#### Scenario: Off the day
- **WHEN** a planned occurrence is skipped
- **THEN** its blocks on that day go and it is planned for the next occurrence

#### Scenario: Nothing to skip
- **WHEN** a task with no rule is skipped
- **THEN** nothing changes
