# Spec Delta

## REMOVED Requirements

### Requirement: A task that repeats is in multiple mode
**Reason**: There is no mode. A task with a repeat rule repeats, and that is all there is to it: it stays open, holds its
next occurrence as an entry and is finished by its tick.
**Migration**: None. Giving a task a repeat and stopping it keep the task's entries as they are.

### Requirement: Converting an open task to multiple adds no entry
**Reason**: There is no mode to convert to. Nothing a task is given, a repeat or a block, adds an entry by itself.
**Migration**: None.

## MODIFIED Requirements

### Requirement: Finishing an occurrence
Finishing an occurrence of a task with a repeat rule SHALL log an entry in its History (ticked, "Done", with the day) and leave the
task open in its project, so every view shows one row, and SHALL NOT complete it or make a copy. Finishing it again
SHALL add another entry, in order. The entry SHALL carry the start and length of the task's block, or else
the time it was done and no length. An occurrence belongs to a time, not only to a day, so a task SHALL have several
on one day, and ticking a block of a task with a repeat rule SHALL finish the occurrence that block is for.

#### Scenario: An entry is logged and the task stays open
- **WHEN** an occurrence of a task with a repeat rule is finished
- **THEN** its History holds an entry "Done" with the day and the task is still open, with no copy

#### Scenario: Finished again
- **WHEN** a task with a repeat rule is finished a second time
- **THEN** its History holds a second entry after the first

#### Scenario: Several in a day
- **WHEN** two blocks of a task with a repeat rule on one day are ticked
- **THEN** each has its own entry, with its own start and length, and the due date has moved on for each

#### Scenario: Done with a block
- **WHEN** an occurrence is finished while the task has a block that day
- **THEN** the entry has that block's start and length

#### Scenario: Done with no block
- **WHEN** an occurrence is finished while the task has no block that day
- **THEN** the entry has the time it was done and no length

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
- **WHEN** Log Done is chosen on a task with no repeat rule
- **THEN** it is planned for no day

### Requirement: A repeating task is planned
A task with a repeat rule SHALL always be planned for a day, and that day SHALL be the date of its next
unticked entry, which is its due date. Taking the planned date off SHALL take the recurring date off too: the next entry
keeps no date and the rule stays, so the task is a candidate by its rule again. A task with no repeat rule
SHALL be planned only by hand.

#### Scenario: A repeating task is planned for its next entry
- **WHEN** a repeat is set on a task with a due date
- **THEN** it is planned for the date of its next unticked entry

#### Scenario: Unplanning takes the recurring date off
- **WHEN** the planned date of a repeating task is taken off
- **THEN** its next entry has no date, its due date is taken off and the rule stays

#### Scenario: An ad hoc task is not planned by itself
- **WHEN** Log Done is chosen on a task with no repeat rule
- **THEN** it is planned for no day

### Requirement: A repeating project is copied
Completing a project that repeats SHALL complete it and make the next project, a copy of the previous one holding
fresh copies of its items, without their due dates, and with the next due date. The next project's ID SHALL
be derived from the previous one, so two devices completing the same project make the same next one, which replay
creates once.

#### Scenario: Completed, then the next
- **WHEN** a weekly project due on a Monday is completed
- **THEN** the completion is written, then the next project with the due date a week on

#### Scenario: Two devices make the same next one
- **WHEN** two devices complete the same repeating project
- **THEN** replay makes one next project, the first in replay order
