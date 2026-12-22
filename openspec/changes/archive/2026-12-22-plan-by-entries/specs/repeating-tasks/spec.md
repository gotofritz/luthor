# Spec Delta

## REMOVED Requirements

### Requirement: Finishing moves the due date on
**Reason**: The Deadline is an external date and the entries are the user's own plan, so finishing an occurrence moves the
next entry and leaves the Deadline alone.
**Migration**: See "Finishing moves the occurrence on".

### Requirement: The next occurrence is an entry
**Reason**: The next entry is no longer tied to the due date, which is now the Deadline.
**Migration**: See "A repeat holds its next occurrence as an entry".

## ADDED Requirements

### Requirement: Finishing moves the occurrence on
Finishing an occurrence of a task with a repeat rule SHALL make the next entry, dated by the rule counted from the
occurrence finished (or from the day it was done, for a rule counted from that), keeping its time of day, and a task
finished late SHALL count from today. It SHALL NOT change the task's Deadline.

#### Scenario: The next entry moves on
- **WHEN** a weekly task whose occurrence is on a Monday is finished that Monday
- **THEN** its next entry is dated the next Monday, and its Deadline is as it was

#### Scenario: Finished late
- **WHEN** a weekly task whose occurrence was on a Monday is finished two weeks later
- **THEN** its next entry is dated the first Monday after the day it was finished

#### Scenario: Counted from completion
- **WHEN** a task repeating every month from the day it is done is finished
- **THEN** its next entry is dated a month later

### Requirement: A repeat holds its next occurrence as an entry
A task with a repeat rule SHALL hold its next occurrence as an unticked entry with a date and no block, made when the repeat
is set and each time an occurrence is finished. The first one SHALL be dated by the day the task is planned for, else by the
first date the rule gives after today. Giving that entry a block or moving its block SHALL change its date with it.

#### Scenario: A repeat makes the next entry
- **WHEN** a repeat is set on a task planned for a Tuesday
- **THEN** the task has an unticked entry dated that Tuesday, with no block

#### Scenario: A repeat on an unplanned task
- **WHEN** a weekly repeat is set on a task planned for no day
- **THEN** it has an unticked entry dated by the rule after today

#### Scenario: Finishing makes the next entry
- **WHEN** an occurrence of a weekly task is finished on a Sunday
- **THEN** its entry is ticked and there is a new unticked entry for the Tuesday the rule gives

#### Scenario: An extra block on the day
- **WHEN** a block is added for today to a task whose next entry is Tuesday, and then ticked
- **THEN** the block takes that entry and its date moves to today, and ticking it leaves one ticked entry today and a new unticked entry on the Tuesday the rule gives

#### Scenario: Moving the block moves the entry
- **WHEN** the block of the next entry is moved to another day
- **THEN** the entry has that day

## MODIFIED Requirements

### Requirement: A repeat and a due date are independent
A task's Deadline SHALL be independent of its repeat (and a rule keeps its counting whether or not the task has a Deadline): switching Repeat on SHALL NOT give it a Deadline, finishing or
skipping an occurrence SHALL NOT move it, and clearing it SHALL NOT change the repeat. Stop Repeating SHALL clear the
rule and keep the task, its entries and its Deadline.

#### Scenario: Repeat without a due date
- **WHEN** a task with no Deadline is given a repeat
- **THEN** it still has none, and its first entry is dated by the rule

#### Scenario: Clearing the due date
- **WHEN** the Deadline of a task that repeats is cleared
- **THEN** the repeat stays as it was

#### Scenario: Stop Repeating
- **WHEN** a task that repeats is stopped
- **THEN** the task stays with its Deadline and its entries and has no rule

### Requirement: Counted from the due date
A rule counted from the previous occurrence SHALL give as the next one the first date of the rule after the date of the
previous occurrence (for a project, its due date) and after today, so a week of missed days does not pile up. A monthly rule SHALL keep the day number, and a
day missing from a shorter month SHALL fall on the last day of it.

#### Scenario: The first date after the due date and after today
- **WHEN** a task repeating every week had its occurrence on Monday and is done the following Friday
- **THEN** its next entry is dated the Monday after that Friday

#### Scenario: A short month
- **WHEN** a task repeating every month had its occurrence on the 31st of January
- **THEN** its next entry is dated the last day of February

### Requirement: Counted on chosen weekdays
A weekly rule on chosen weekdays SHALL give the next of those days after the date of the previous occurrence and after today, and
an every-second-week rule SHALL count weeks from the one the previous occurrence is in.

#### Scenario: Monday and Thursday
- **WHEN** a task repeating on Monday and Thursday had its occurrence on Monday
- **THEN** its next entry is dated the Thursday

#### Scenario: Every second week
- **WHEN** a task repeating every second week on Monday and Thursday had its occurrence on Thursday
- **THEN** its next entry is dated the Monday of the week after next

### Requirement: Skipping an occurrence
Skip This One SHALL move the next entry to the date the rule gives after it, plan the task for that date, take its blocks
off the day, and log nothing, because the occurrence was not done. A task with no rule SHALL have nothing to skip.

#### Scenario: Skipped, the due date moves on
- **WHEN** an occurrence of a repeating task is skipped
- **THEN** its next entry moves on by the rule, its Deadline is as it was, no entry is logged and the task stays open

#### Scenario: Off the day
- **WHEN** a planned occurrence is skipped
- **THEN** its blocks on that day go and it is planned for the next occurrence

#### Scenario: Nothing to skip
- **WHEN** a task with no rule is skipped
- **THEN** nothing changes

### Requirement: A repeating task is planned
A task with a repeat rule SHALL always be planned for a day, and that day SHALL be the date of its next
unticked entry. Taking the planned date off SHALL take the recurring date off too: the next entry
keeps no date and the rule stays, so the task is a candidate by its rule again. A task with no repeat rule
SHALL be planned only by hand.

#### Scenario: A repeating task is planned for its next entry
- **WHEN** a repeat is set on a task with a due date
- **THEN** it is planned for the date of its next unticked entry

#### Scenario: Unplanning takes the recurring date off
- **WHEN** the planned date of a repeating task is taken off
- **THEN** its next entry has no date and the rule stays, and its Deadline is as it was

#### Scenario: An ad hoc task is not planned by itself
- **WHEN** Log Done is chosen on a task with no repeat rule
- **THEN** it is planned for no day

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
- **THEN** each has its own entry, with its own start and length, and the next entry has moved on for each

#### Scenario: Done with a block
- **WHEN** an occurrence is finished while the task has a block that day
- **THEN** the entry has that block's start and length

#### Scenario: Done with no block
- **WHEN** an occurrence is finished while the task has no block that day
- **THEN** the entry has the time it was done and no length
