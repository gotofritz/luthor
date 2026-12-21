# repeating-tasks Specification

## Purpose

Routines (pay the rent, water the plants, the weekly report) are captured once and come back. A task that repeats
is in multiple mode: one task that stays open however often it is done, holding its next occurrence as an entry. A project
that repeats is still copied when it is completed. This spec holds the rule that works out the next date, how a
repeat relates to the due date, and what finishing, skipping and giving up an occurrence does. The user-facing
description is in `docs/guide.md`, "Repeating tasks"; the events are in `docs/event-reference.md`.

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
A rule counted from the due date SHALL give as the next due date the first date of the rule after the previous due
date and after today, so a week of missed days does not pile up. A monthly rule SHALL keep the day number, and a
day missing from a shorter month SHALL fall on the last day of it.

#### Scenario: The first date after the due date and after today
- **WHEN** a task repeating every week was due on Monday and is done the following Friday
- **THEN** its next due date is the Monday after that Friday

#### Scenario: A short month
- **WHEN** a task repeating every month was due on the 31st of January
- **THEN** its next due date is the last day of February

### Requirement: Counted on chosen weekdays
A weekly rule on chosen weekdays SHALL give the next of those days after the previous due date and after today, and
an every-second-week rule SHALL count weeks from the one the previous due date is in.

#### Scenario: Monday and Thursday
- **WHEN** a task repeating on Monday and Thursday was due on Monday
- **THEN** its next due date is the Thursday

#### Scenario: Every second week
- **WHEN** a task repeating every second week on Monday and Thursday was due on Thursday
- **THEN** its next due date is the Monday of the week after next

### Requirement: Counted from the day it is done
A rule counted from the day the task is done SHALL give as the next due date the day it is done plus the interval,
whatever the previous due date was, and weekdays SHALL not apply.

#### Scenario: A week after it is done
- **WHEN** a task repeating every week from the day it is done is done on a Friday
- **THEN** its next due date is the Friday after

### Requirement: A repeat and a due date are independent
Switching Repeat on SHALL NOT give a task a due date, and a task with no due date SHALL repeat from the day it is
done. Clearing the due date of a task that repeats SHALL keep the repeat and switch it to counting from the day it
is done. Stop Repeating SHALL clear the rule and keep the task and its due date.

#### Scenario: Repeat without a due date
- **WHEN** a task with no due date is given a repeat
- **THEN** it still has no due date and repeats from the day it is done

#### Scenario: Clearing the due date
- **WHEN** the due date of a task that repeats is cleared
- **THEN** the repeat stays and counts from the day the task is done

#### Scenario: Stop Repeating
- **WHEN** a task that repeats is stopped
- **THEN** the task stays with its due date and has no rule

### Requirement: A task that repeats is in multiple mode
A task that has a repeat rule SHALL be a task in multiple mode. Giving a task a repeat SHALL make it one or keep it one,
and stopping the repeat of a task that was standalone SHALL make it an ordinary task again.

#### Scenario: A repeat makes a series
- **WHEN** a standalone task is given a repeat
- **THEN** it shows as a task in multiple mode, and as a standalone task again when the repeat is stopped

#### Scenario: Steps given a repeat
- **WHEN** a task in multiple mode is given a repeat
- **THEN** it stays in multiple mode

#### Scenario: Another mode stops the repeat
- **WHEN** standalone is chosen for a task that has a rule
- **THEN** the rule is stopped in the same command

### Requirement: Finishing an occurrence
Finishing an occurrence of a task in multiple mode SHALL log an entry in its History (ticked, "Done", with the day) and leave the
task open in its project, so every view shows one row, and SHALL NOT complete it or make a copy. Finishing it again
SHALL add another entry, in order. The entry SHALL carry the start and length of the task's block, or else
the time it was done and no length. An occurrence belongs to a time, not only to a day, so a task SHALL have several
on one day, and ticking a block of a task with a repeat rule SHALL finish the occurrence that block is for.

#### Scenario: An entry is logged and the task stays open
- **WHEN** an occurrence of a task in multiple mode is finished
- **THEN** its History holds an entry "Done" with the day and the task is still open, with no copy

#### Scenario: Finished again
- **WHEN** a task in multiple mode is finished a second time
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

### Requirement: Finishing moves the due date on
Finishing an occurrence of a task with a rule SHALL move its due date on by the rule, which makes the next unticked entry
(see "The next occurrence is an entry"), keeping whether it is a hard deadline or a target, and its time. A task that is finished late SHALL count the next due date from today. A
rule counted from the day it is done SHALL give a due date to a task that has none.

#### Scenario: The due date moves on
- **WHEN** a weekly task with a hard due date on a Monday, at 10:00, is finished that Monday
- **THEN** its due date is the next Monday, still hard and at 10:00

#### Scenario: Finished late
- **WHEN** a weekly task due on a Monday is finished two weeks later
- **THEN** its next due date is the first Monday after the day it was finished, not the one after the old due date

#### Scenario: Counted from completion with no due date
- **WHEN** a task repeating every month from the day it is done, with no due date, is finished
- **THEN** it has a due date a month later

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
fresh copies of its items, without their due or start dates, and with the next due date. The next project's ID SHALL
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

### Requirement: The next occurrence is an entry
A task with a repeat rule SHALL hold its next occurrence as an unticked entry with a date and no block, made when the
repeat is set and each time an occurrence is finished, and its due date SHALL be the date of its next unticked entry,
or the date the rule gives when it has none. Giving that entry a block, moving its block or changing its date SHALL
change the due date with it. Finishing an occurrence SHALL make the next entry, dated by the rule counted from the
day it was finished, so an occurrence done at any time of the day, and several in a day, change nothing else.

#### Scenario: A repeat makes the next entry
- **WHEN** a repeat is set on a task due on a Tuesday
- **THEN** the task has an unticked entry dated that Tuesday, with no block, and its due date is that Tuesday

#### Scenario: Finishing makes the next entry
- **WHEN** an occurrence of a weekly task is finished on a Sunday
- **THEN** its entry is ticked and there is a new unticked entry for the Tuesday the rule gives, which is the due date

#### Scenario: An extra block on the day
- **WHEN** a block is added for today to a task whose next entry is Tuesday, and then ticked
- **THEN** the block takes that entry and its date moves to today, and ticking it leaves one ticked entry today and a new unticked entry on the Tuesday the rule gives

#### Scenario: Moving the block moves the due date
- **WHEN** the block of the next entry is moved to another day
- **THEN** the due date is that day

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

### Requirement: Converting an open task to multiple adds no entry
Converting an open standalone task to multiple mode SHALL add no entry to its History. Changing the mode of a task
that is not open SHALL be refused: a completed standalone task is converted by Add Another Block (see `day-calendar`),
which makes what was done its first entry.

#### Scenario: An open standalone task adds no entry
- **WHEN** an open standalone task is converted to multiple
- **THEN** its History is empty

#### Scenario: A completed task keeps its mode
- **WHEN** the mode of a completed standalone task is set to multiple
- **THEN** the change is refused and the task stays standalone
