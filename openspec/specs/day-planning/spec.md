# day-planning Specification

## Purpose

Today plans one day of a context: the tasks planned for the day, laid out on the hour grid from the day start, and the
candidates that could be pulled in. A task can be planned, put in order, deferred, delegated (Waiting for), sent to
someday or dropped. This spec holds what each does and which tasks are offered. Blocks on the grid are in
`day-calendar` and `blocks`, due dates ranking candidates in `due-and-start-dates`. The user-facing description is in
`docs/user-guide.md`, "Today".

## Requirements

### Requirement: Planning a task for a day
Planning an open task for a day SHALL give an entry of the task that date: the first unticked entry with no block that is not
dated that day, or a dash made for it when there is none (and none is made when an open block already stands for the task that
day), and SHALL write nothing for a task already on that day. A task that is not open SHALL be refused, a someday task SHALL
be promoted to no priority first, and a delegated task SHALL be reclaimed first, so planning it takes it back. Moving a task from a day
to another SHALL give the entry dated the first the second, and take its blocks of the first along; taking a task off a day SHALL
remove the dash made for the plan, or clear the date of any other entry, and take its blocks there off. A task SHALL have no
planned day of its own: no event stores one, and `TaskScheduled` and `TaskUnscheduled` of an old log plan nothing. Completing,
dropping or taking a task to another context SHALL put it on no day.

#### Scenario: Planned
- **WHEN** an open task with no entry is planned for a day
- **THEN** it has a dash dated that day and is in that day's plan

#### Scenario: An entry takes the day
- **WHEN** a task with an unticked, undated entry and no block is planned for a day
- **THEN** that entry is dated that day and no entry is made

#### Scenario: Moved to another day
- **WHEN** a planned task is planned for another day
- **THEN** its entry has the new date and it stays one task

#### Scenario: Same day
- **WHEN** a task is planned for a day it is already on
- **THEN** nothing is written

#### Scenario: A someday task
- **WHEN** a someday task is planned
- **THEN** it has no priority and is in that day's plan

#### Scenario: A someday task is promoted in one step
- **WHEN** a someday task is planned and the planning is undone
- **THEN** it is off the day and has the someday priority again

#### Scenario: A delegated task
- **WHEN** a delegated task is planned
- **THEN** it is reclaimed first, so planning it takes it back

#### Scenario: Taken off its day
- **WHEN** a planned task is taken off its day
- **THEN** the dash made for the plan is removed, any other entry keeps its text with no date, and the task is on no day

#### Scenario: Completed
- **WHEN** a planned task is completed
- **THEN** it is on no day, and the review of the day it was planned for still lists it

### Requirement: The order of the plan
Without an order of the user's own, the plan SHALL put priority A before B before C and no priority last, equal
priorities following the order of their project and then capture order, and each place SHALL be explained by its
priority. An order the user gave SHALL win over priority and be kept, tasks added after it SHALL follow it in suggested
order, an order naming tasks no longer in the plan SHALL skip them, and an order of another day SHALL not apply. Moving
a task earlier or later SHALL write the whole order of the day, and SHALL do nothing past either end.

#### Scenario: Priority decides
- **WHEN** a day's plan has no order of its own
- **THEN** A comes before B before C, and no priority last

#### Scenario: Each place is explained
- **WHEN** a plan is suggested
- **THEN** each place says its priority is why

#### Scenario: My order wins
- **WHEN** the user puts the tasks in an order of their own
- **THEN** it wins over priority and is kept after a relaunch

#### Scenario: Added after my order
- **WHEN** a task is added after the user's order
- **THEN** it follows the ordered tasks

#### Scenario: Another day's order
- **WHEN** an order was given for another day
- **THEN** it does not apply

#### Scenario: Moved
- **WHEN** a planned task is moved earlier or later
- **THEN** the whole order of the day is written

#### Scenario: Past either end
- **WHEN** the first task is moved earlier or the last later
- **THEN** nothing is written

### Requirement: Estimates in the plan
A task in the plan SHALL count for its estimate, and a task with none SHALL count at the default estimate and be
flagged. A project SHALL never be planned, only its tasks, and its own estimate SHALL not count.

#### Scenario: No estimate
- **WHEN** a planned task has no estimate
- **THEN** it counts at the default estimate and is flagged

### Requirement: The day start and the layout
A day SHALL start at 09:00 unless the setting says otherwise, and change at 04:00 unless the setting says otherwise;
a value that is not a time SHALL fall back, and clearing the setting SHALL go back. Planned tasks with no time of their
own SHALL follow one another from the day start as long as their estimates, a task with a start of its own SHALL stand
there and the others SHALL go round it, and none SHALL start before a given time such as now.

#### Scenario: Nine
- **WHEN** a day has no day start setting
- **THEN** it starts at 09:00

#### Scenario: The setting moves it
- **WHEN** the day start is set to another time
- **THEN** the tasks follow one another from that time

#### Scenario: The day changes at four
- **WHEN** no setting says otherwise
- **THEN** the day changes at 04:00

#### Scenario: A task with a start of its own
- **WHEN** a task has a start of its own
- **THEN** it stands there and the others go round it

### Requirement: Waiting for someone
Delegating an open task SHALL record who has it, since when and optionally a follow-up date, add a ticked entry "waiting for <name>" with that day and no minutes, take the task off its day and leave
it open; no note SHALL be written. Delegating again to the same person on the same terms SHALL write nothing, to
someone else SHALL replace the first, and a blank name SHALL be refused. A delegated task SHALL not be a candidate
until its follow-up date, or until it is reclaimed when it has none, and the Waiting for list SHALL show who has each
task and since when, the longest wait first, with a follow-up that has come flagged. Reclaiming SHALL end the
delegation and add a ticked entry "stopped waiting for <name>" with that day and
no minutes, and completing the task SHALL end the delegation too. Making and ending a wait SHALL be one step to undo,
entry included. The context menu of a task SHALL offer Wait for… while it is not waiting and Stop Waiting
while it is, never both.

#### Scenario: Delegated
- **WHEN** a task is delegated to a person with a follow-up date
- **THEN** it is waiting on them since that day and has left its day

#### Scenario: Delegated with entries
- **WHEN** a task that has entries is delegated
- **THEN** a ticked entry "waiting for" the person is added to its entries and no note is

#### Scenario: Reclaimed with entries
- **WHEN** a task that has entries is reclaimed, or planned while it is waiting
- **THEN** a ticked entry "stopped waiting for" the person is added to its entries and no note is

#### Scenario: Delegating a task with no entries
- **WHEN** a task with no entries is delegated
- **THEN** its entries are a ticked "waiting for" the person on that day with no minutes, and its notes are as they were

#### Scenario: Reclaiming a task with no entries
- **WHEN** a waiting task is reclaimed, or is planned
- **THEN** its entries end with a ticked "stopped waiting for" the person on that day

#### Scenario: Undoing a wait
- **WHEN** delegating a task is undone
- **THEN** it has the entries it had and is not waiting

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

### Requirement: Someday, drop and defer
Sending a task to someday SHALL take it off its day and give it the someday priority, so it leaves the plan and becomes
a candidate again, last. Dropping a task SHALL take it out of every list, its project too, and forget its day. Deferring a
task to tomorrow SHALL move the same task to the day after the one shown, duplicating nothing.

#### Scenario: Someday
- **WHEN** a planned task is sent to someday
- **THEN** it is off its day, has the someday priority and is a candidate, last

#### Scenario: Dropped
- **WHEN** a task is dropped
- **THEN** it is in no list, and its day is forgotten

#### Scenario: Deferred
- **WHEN** a planned task is deferred
- **THEN** the same task is planned for the next day, and nothing is duplicated

### Requirement: Showing and filling a day
Today SHALL start on the day of the clock, and the next day, the previous day and today again SHALL be shown without
clearing another day's plan. Adding a task, or several selected tasks in the order the list shows them, SHALL put it in
the plan of the day shown after what the plan holds, and removing a task from the plan SHALL make it a candidate again.

#### Scenario: Starts today
- **WHEN** Today is opened
- **THEN** it shows the day of the clock

#### Scenario: Moving between days
- **WHEN** the next day, the previous day and today are shown in turn
- **THEN** no other day's plan is changed

#### Scenario: Added to the plan
- **WHEN** a task is added to the plan of the day shown
- **THEN** it is in the plan, after what the plan holds

#### Scenario: Several at once
- **WHEN** several selected tasks are added
- **THEN** they join the plan in the order the list shows them

#### Scenario: Removed from the plan
- **WHEN** a task is removed from the plan
- **THEN** it is a candidate again

### Requirement: A task is on a day
A task SHALL be on a day when it has an unticked entry dated that day or an open block that day, and the plan of a day SHALL
be the tasks on it. A task SHALL be on any number of days. Changing the date of an entry SHALL change the days the task is on,
and an entry or block that is ticked, or of a task that is completed, dropped, delegated or in another context, SHALL put it
on no day.

#### Scenario: An entry puts a task on a day
- **WHEN** a task has an unticked entry dated a day
- **THEN** it is in the plan of that day

#### Scenario: On several days
- **WHEN** a task has unticked entries dated Monday and Wednesday
- **THEN** it is in the plan of both days

#### Scenario: A ticked entry does not
- **WHEN** the only entry dated a day is ticked
- **THEN** the task is not on that day any more

#### Scenario: The entry plans the task
- **WHEN** the date of an unticked entry is changed
- **THEN** the task is on the new date and no longer on the old one

#### Scenario: A completed task is on no day
- **WHEN** a task is completed or dropped
- **THEN** it is on no day

### Requirement: An entry with no block has a stretch
Every unticked entry dated a day that has no block SHALL be drawn on that day's hour grid as a stretch as long as the task's
estimate, whether the task has other blocks that day (ticked or not) or none, and SHALL give way to a block when one is made for
it. A task with such an entry is on the day, so it SHALL not be a candidate for it, and a task whose entries are dated other
days SHALL be a candidate.

#### Scenario: Next to done blocks
- **WHEN** a task has two ticked blocks today and an unticked entry dated today with no block
- **THEN** the entry is drawn as a stretch on today's grid and the task is not a candidate for today

#### Scenario: Next to an open block
- **WHEN** a task has an open block today and another unticked entry dated today with no block
- **THEN** both are drawn, the block where it stands and the entry as a stretch

#### Scenario: A block replaces the stretch
- **WHEN** a block is made for the entry
- **THEN** the stretch is gone and the block stands in its place

#### Scenario: An entry of another day is no stretch
- **WHEN** a task has an unticked entry dated tomorrow and none today
- **THEN** nothing is drawn for it today, it is a candidate today and its stretch is on tomorrow's grid

### Requirement: Done items in the candidates list
The candidates list of a day SHALL end with a Done section holding the tasks completed on that day (or standing on its grid as done) and the open tasks that
have a ticked block on it, one row for each task, dimmed with the title struck through, below the candidates and the leftovers.
A row of it SHALL be selected, show its card and be ticked back open like any row. The header of the list SHALL offer a Show done
items choice, on to begin with and kept for the device, which hides the section when off. The section SHALL be empty, and have no
heading, when nothing was done on the day.

#### Scenario: Completed that day
- **WHEN** a task was completed on the day shown
- **THEN** it is in the Done section, dimmed

#### Scenario: A ticked block
- **WHEN** an open task has a ticked block on the day shown
- **THEN** it is in the Done section, dimmed, as well as wherever its open work is

#### Scenario: Another day
- **WHEN** another day is shown
- **THEN** the Done section holds what was done on that day

#### Scenario: Hidden
- **WHEN** Show done items is off
- **THEN** the Done section is not listed, and turning it on lists it again

#### Scenario: Kept
- **WHEN** Show done items is turned off and the app is launched again
- **THEN** it is still off

#### Scenario: Nothing done
- **WHEN** nothing was done on the day shown
- **THEN** there is no Done section

### Requirement: The selected row is in view
When a task is selected from outside the candidates list, by clicking its block on the hour grid or a done block, its row, in
whichever section, SHALL be scrolled into view and highlighted. A selection made in the list itself SHALL not scroll it.

#### Scenario: From the grid
- **WHEN** a block is clicked on the grid and its task has a row in the list
- **THEN** the row is selected and asked to be scrolled into view

#### Scenario: From the list
- **WHEN** a row is clicked in the list
- **THEN** the list is not asked to scroll

### Requirement: The candidates for a day
The candidates for a day SHALL be the clarified open tasks of the context that are not already in the day's plan, the
most urgent first. A task still in the Inbox SHALL not be a candidate, nor SHALL a task of another context or a project
itself, and only the next actions of a sequential project SHALL be. A someday task SHALL be a candidate on the same
terms as a task with no priority, after all the others. A task planned for another day SHALL be a candidate, after all
the others however high its priority, to pull forward, and on its own day it SHALL be in the plan instead.

#### Scenario: Clarified tasks
- **WHEN** a day's candidates are listed
- **THEN** the clarified open tasks are there, the most urgent first

#### Scenario: The Inbox
- **WHEN** a task is still in the Inbox
- **THEN** it is not a candidate until it is clarified

#### Scenario: Already planned
- **WHEN** a task is in the day's plan
- **THEN** it is not a candidate

#### Scenario: A someday task is a candidate
- **WHEN** a clarified task has the someday priority
- **THEN** it is a candidate, after every task with another priority

#### Scenario: A sequential project
- **WHEN** a sequential project holds several tasks
- **THEN** only its next action is a candidate

#### Scenario: A someday task in a project
- **WHEN** a someday task is the next action of its project but for its priority
- **THEN** it is a candidate, and a task a sequential project holds back is not

#### Scenario: Planned for another day
- **WHEN** a task is planned for another day
- **THEN** it is a candidate at the bottom, to pull forward

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it never shows
