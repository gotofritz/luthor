# Spec Delta

## MODIFIED Requirements

### Requirement: What a compaction keeps
A compaction SHALL keep the library the same, in fewer events, and carry over the plan of the days, the daily review, the blocks
of tasks and untracked blocks (ticked ones included, those of a deleted task not), and a task's entries in order with
their ticks, days and minutes. Imported calendar events SHALL survive in the context they were imported into and stay matched
to their task. The blocks of a finished task SHALL be kept, ticked or not, and the estimate a task was planned with SHALL be
kept when it was estimated again afterwards. The rebuilt library SHALL carry the time of the compaction and a carried-over
review keep its own. An empty library SHALL leave an empty log, and a year of heavy use SHALL compact and keep the days.

#### Scenario: The library is kept
- **WHEN** the log is compacted
- **THEN** the library is the same afterwards, in fewer events

#### Scenario: The plan and the review
- **WHEN** the log is compacted
- **THEN** the plan of the days and the daily review are kept

#### Scenario: Blocks
- **WHEN** the log is compacted
- **THEN** the blocks of tasks and untracked blocks are carried over, those of a deleted task not

#### Scenario: Blocks of a finished task
- **WHEN** a task was done or dropped
- **THEN** its blocks are kept, ticked or not

#### Scenario: Mode and entries
- **WHEN** the log is compacted
- **THEN** the entries of a task are carried over, in order

#### Scenario: Imported events
- **WHEN** the log is compacted
- **THEN** imported calendar events survive in the context they were imported into

#### Scenario: Matched events
- **WHEN** the log is compacted
- **THEN** an imported event stays matched to its task

#### Scenario: A rematched event
- **WHEN** an event was matched to a task that was matched to another one since, and that one is deleted
- **THEN** the event stays unmatched

#### Scenario: The planned estimate
- **WHEN** a task was estimated again after it was planned
- **THEN** the estimate it was planned with is kept

#### Scenario: Times after a compaction
- **WHEN** the log is compacted
- **THEN** the rebuilt library carries the time of the compaction and a carried-over review keeps its own

#### Scenario: An empty library
- **WHEN** the library is empty
- **THEN** the log is left empty

#### Scenario: A year of use
- **WHEN** a year of heavy use is compacted
- **THEN** it compacts and keeps the days

#### Scenario: A cleared start time
- **WHEN** a start time set the old way was cleared by planning the task again
- **THEN** it does not come back

#### Scenario: A finished task's start time
- **WHEN** a start time is left on a task that was done, dropped or handed over
- **THEN** it does not stop a compaction

#### Scenario: Random logs
- **WHEN** a log the app could have written is compacted
- **THEN** compacting never refuses it
