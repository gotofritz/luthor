## ADDED Requirements

### Requirement: A series with a recurring date is planned
A series that has a recurring date SHALL always be planned for a day, and that day SHALL be the date of its next
occurrence. Taking the planned date off SHALL take the recurring date off too.

#### Scenario: A series with a due date is planned for it
- **WHEN** a standalone task with a due date is converted to a series and given a repeat
- **THEN** it is planned for the date of its next occurrence

#### Scenario: Unplanning takes the recurring date off
- **WHEN** the planned date of a series is taken off
- **THEN** its recurring date is taken off as well

### Requirement: Converting to a series keeps the task as its first entry
Converting a standalone task to a series or to steps SHALL create its History with what the standalone task was as the
first entry: ticked, with its day, if the task was done, and none if it was open.

#### Scenario: A done standalone task becomes the first entry
- **WHEN** a standalone task that was ticked done on a day is converted to a series
- **THEN** its History starts with an entry ticked on that day

#### Scenario: An open standalone task adds no entry
- **WHEN** an open standalone task is converted to a series
- **THEN** its History is empty

## MODIFIED Requirements

### Requirement: Finishing and the day's plan
Finishing an occurrence SHALL tick the task's blocks on that day, which stay on the calendar as done, and SHALL
leave its blocks on other days alone. A series with a recurring date SHALL be planned for its next occurrence
afterwards, whatever day it was planned for before, and a series with no recurring date SHALL be planned for no day.

#### Scenario: Blocks of the day stay, ticked
- **WHEN** a series with two blocks today and one on a later day is finished today
- **THEN** the two blocks today are ticked and the later one is not

#### Scenario: Planned for today
- **WHEN** a series planned for today is finished
- **THEN** it is planned for the date of its next occurrence

#### Scenario: Planned for an earlier day
- **WHEN** a series left over from an earlier day is finished
- **THEN** it is planned for the date of its next occurrence

#### Scenario: Planned for a later day
- **WHEN** a series planned for a later day is finished
- **THEN** it is planned for the date of its next occurrence

#### Scenario: No recurring date
- **WHEN** a series with no recurring date is finished
- **THEN** it is planned for no day

### Requirement: Skipping an occurrence
Skip This One SHALL move the due date on by the rule, plan the series for the next occurrence, take its blocks off the
day, and log nothing, because the occurrence was not done. A series with no rule SHALL have nothing to skip.

#### Scenario: Skipped, the due date moves on
- **WHEN** an occurrence of a series is skipped
- **THEN** its due date moves on by the rule, no entry is logged and the task stays open

#### Scenario: Off the day
- **WHEN** a planned occurrence is skipped
- **THEN** its blocks on that day go and it is planned for the next occurrence

#### Scenario: Nothing to skip
- **WHEN** a series with no rule is skipped
- **THEN** nothing changes
