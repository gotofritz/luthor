# Spec Delta

## ADDED Requirements

### Requirement: Deadlines rank the candidates
Among the candidates for a day, a task with a hard deadline that is due or overdue SHALL come ahead of its priority
peers, an earlier deadline before a later one and, on the same day, an earlier time first (a task with no time
counting as 09:00). A time SHALL never beat a day, and SHALL NOT pass a higher priority due the same number of days
off. A deadline far off SHALL rank below nearer, or undated, tasks of a lower priority, and a target date SHALL rank
like a deadline, its entry saying it is a target. A deadline SHALL never plan the task by itself, an unclarified task
SHALL be offered too, so a deadline is not missed. A someday task SHALL be a candidate whatever its deadline, after the others.

#### Scenario: Ahead of its peers
- **WHEN** a task has a hard deadline that is due
- **THEN** it comes ahead of its priority peers among the candidates

#### Scenario: Overdue
- **WHEN** a task's hard deadline is past
- **THEN** it comes ahead of its priority peers too

#### Scenario: The earlier deadline first
- **WHEN** two tasks have deadlines on different days
- **THEN** the earlier deadline comes first

#### Scenario: The earlier time first
- **WHEN** two tasks are due the same day at different times
- **THEN** the earlier time comes first, whatever their capture order

#### Scenario: A time never beats a day
- **WHEN** one task is due a day earlier but later in the day
- **THEN** it still comes first

#### Scenario: A far deadline
- **WHEN** a critical task is due in six months
- **THEN** it ranks below a nearer important one

#### Scenario: A target date ranks like a deadline
- **WHEN** a task has a target date
- **THEN** it ranks like a deadline, and its entry says it is a target

#### Scenario: A someday task with a deadline
- **WHEN** a someday task has a deadline
- **THEN** it is a candidate after the others, the deadline not moving it up

#### Scenario: Never planned by a deadline
- **WHEN** a task has a deadline
- **THEN** it is a candidate, not planned

## REMOVED Requirements

### Requirement: A deadline ranks the candidates
**Reason**: A someday task is now a candidate, so its scenario "Someday is not offered" cannot stay; "Deadlines rank the candidates" replaces it with the other scenarios unchanged.
**Migration**: See "Deadlines rank the candidates" in this change.
