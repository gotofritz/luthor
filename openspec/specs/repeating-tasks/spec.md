# repeating-tasks Specification

## Purpose

Routines (pay the rent, water the plants, the weekly report) are captured once and come back. A task that repeats
is one task that stays open however often it is done, holding its next occurrence as an entry. A project
that repeats is still copied when it is completed. This spec holds the rule that works out the next date, how a
repeat relates to the due date, and what finishing, skipping and giving up an occurrence does. The user-facing
description is in `docs/user-guide.md`, "Repeating tasks"; the events are in `docs/event-reference.md`.

## Requirements

### Requirement: A repeat rule
A repeat rule SHALL say how often (every N days, weeks, months or years, N at least one), optionally on which
weekdays, and whether to count from the due date or from the day the task is done. A count below one SHALL read as
one. Weekdays SHALL be kept only for a weekly rule counted from the due date. A rule never ends.

#### Scenario: A count below one
- **WHEN** a rule is made every 0 days or every -3 weeks
- **THEN** it reads every 1

#### Scenario: Weekdays only for a fixed weekly rule
- **WHEN** weekdays are given to a monthly rule, or to a weekly rule counted from the day it is done
- **THEN** the rule keeps no weekdays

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

### Requirement: Counted from the day it is done
A rule counted from the day the task is done SHALL give as the next due date the day it is done plus the interval,
whatever the previous due date was, and weekdays SHALL not apply.

#### Scenario: A week after it is done
- **WHEN** a task repeating every week from the day it is done is done on a Friday
- **THEN** its next due date is the Friday after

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

### Requirement: Giving a repeating task up
Drop Task and Send to Someday SHALL end a repeating task: dropping writes no next task, and sending it to someday clears
the rule. Skip is the way to pass over one occurrence.

#### Scenario: Dropped
- **WHEN** a task that repeats is dropped
- **THEN** only the drop is written and no next occurrence is made

#### Scenario: Sent to someday
- **WHEN** a task that repeats is sent to someday
- **THEN** its rule is cleared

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

### Requirement: What the copy holds
The next project SHALL have the same title, notes, kind, priority, estimate, tags and rule as the previous one, and
SHALL be in the same parent when that is still open. It SHALL NOT copy the day the project was planned for or its
delegation.

#### Scenario: The copy
- **WHEN** a repeating project recurs
- **THEN** the next one has the title, tags and rule of the one before, in its parent, with the new due date

#### Scenario: Not copied
- **WHEN** a repeating project recurs
- **THEN** the day it was planned for and its delegation are not copied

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
