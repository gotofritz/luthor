# repeating-tasks Specification

## Purpose

Routines (pay the rent, water the plants, the weekly report) are captured once and come back. A task that repeats
is a **series**: one task that stays open however often it is done, with a History of the occurrences. A project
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

### Requirement: A task that repeats is a series
A task that has a repeat rule SHALL be a series. Giving a task in steps mode a repeat SHALL make it a series, and
stopping the repeat of a task that was standalone SHALL make it an ordinary task again.

#### Scenario: A repeat makes a series
- **WHEN** a standalone task is given a repeat
- **THEN** it shows as a series, and as a standalone task again when the repeat is stopped

#### Scenario: Steps given a repeat
- **WHEN** a task in steps mode is given a repeat
- **THEN** it becomes a series

#### Scenario: Another mode stops the repeat
- **WHEN** standalone or steps is chosen for a task that has a rule
- **THEN** the rule is stopped in the same command

### Requirement: Finishing an occurrence of a series
Finishing an occurrence of a series SHALL log an entry in its History (ticked, "Done", with the day) and leave the
task open in its project, so every view shows one row, and SHALL NOT complete it or make a copy. Finishing it again
SHALL add another entry, in order. The entry SHALL carry the start and length of the task's block that day, or else
the time it was done and no length.

#### Scenario: An entry is logged and the task stays open
- **WHEN** an occurrence of a series is finished
- **THEN** its History holds an entry "Done" with the day and the task is still open, with no copy

#### Scenario: Finished again
- **WHEN** a series is finished a second time
- **THEN** its History holds a second entry after the first

#### Scenario: Done with a block
- **WHEN** an occurrence is finished while the task has a block that day
- **THEN** the entry has that block's start and length

#### Scenario: Done with no block
- **WHEN** an occurrence is finished while the task has no block that day
- **THEN** the entry has the time it was done and no length

### Requirement: Finishing moves the due date on
Finishing an occurrence of a series with a rule SHALL move its due date on by the rule, keeping whether it is a
hard deadline or a target, and its time. A series that is finished late SHALL count the next due date from today. A
rule counted from the day it is done SHALL give a due date to a series that has none.

#### Scenario: The due date moves on
- **WHEN** a weekly series with a hard due date on a Monday, at 10:00, is finished that Monday
- **THEN** its due date is the next Monday, still hard and at 10:00

#### Scenario: Finished late
- **WHEN** a weekly series due on a Monday is finished two weeks later
- **THEN** its next due date is the first Monday after the day it was finished, not the one after the old due date

#### Scenario: Counted from completion with no due date
- **WHEN** a series repeating every month from the day it is done, with no due date, is finished
- **THEN** it has a due date a month later

### Requirement: Finishing and the day's plan
Finishing an occurrence SHALL tick the task's blocks on that day, which stay on the calendar as done, and SHALL
leave its blocks on other days alone. A task planned for that day or for an earlier one (left over) SHALL be
planned for no day afterwards, and a task planned for a later day SHALL stay planned for it.

#### Scenario: Blocks of the day stay, ticked
- **WHEN** a series with two blocks today and one on a later day is finished today
- **THEN** the two blocks today are ticked and the later one is not

#### Scenario: Planned for today
- **WHEN** a series planned for today is finished
- **THEN** it is planned for no day

#### Scenario: Planned for an earlier day
- **WHEN** a series left over from an earlier day is finished
- **THEN** it is planned for no day

#### Scenario: Planned for a later day
- **WHEN** a series planned for a later day is finished
- **THEN** it stays planned for that day

### Requirement: Skipping an occurrence
Skip This One SHALL move the due date on by the rule, take the task and its blocks off the day, and log nothing,
because the occurrence was not done. A series with no rule SHALL have nothing to skip.

#### Scenario: Skipped, the due date moves on
- **WHEN** an occurrence of a series is skipped
- **THEN** its due date moves on by the rule, no entry is logged and the task stays open

#### Scenario: Off the day
- **WHEN** a planned occurrence is skipped
- **THEN** the task leaves its day and its blocks on that day go

#### Scenario: Nothing to skip
- **WHEN** a series with no rule is skipped
- **THEN** nothing changes

### Requirement: Giving a series up
Drop Task and Send to Someday SHALL end a series: dropping writes no next task, and sending it to someday clears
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
