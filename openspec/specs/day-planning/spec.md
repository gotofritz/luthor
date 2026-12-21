# day-planning Specification

## Purpose

Today plans one day of a context: the tasks planned for the day, laid out on the hour grid from the day start, and the
candidates that could be pulled in. A task can be planned, put in order, deferred, delegated (Waiting for), sent to
someday or dropped. This spec holds what each does and which tasks are offered. Blocks on the grid are in
`day-calendar` and `blocks`, due dates ranking candidates in `due-and-start-dates`. The user-facing description is in
`docs/guide.md`, "Today".

## Requirements

### Requirement: Planning a task for a day
Scheduling an open task SHALL write one event and plan it for that day, scheduling it again SHALL move it, and
scheduling it for the day it has SHALL write nothing. A task that is not open SHALL be refused, a someday task SHALL
have to be promoted first, and a delegated task SHALL be reclaimed first, so scheduling it takes it back. Taking a task
off its day SHALL write one event, and nothing for a task with no day. Completing, dropping or taking a task to another
context SHALL forget its day.

#### Scenario: Planned
- **WHEN** an open task is scheduled for a day
- **THEN** one event is written and the task is planned for that day

#### Scenario: Moved to another day
- **WHEN** a planned task is scheduled for another day
- **THEN** it moves and stays one task

#### Scenario: Same day
- **WHEN** a task is scheduled for the day it already has
- **THEN** nothing is written

#### Scenario: A someday task
- **WHEN** a someday task is scheduled
- **THEN** it is refused until it is promoted

#### Scenario: A delegated task
- **WHEN** a delegated task is scheduled
- **THEN** it is reclaimed first, so scheduling it takes it back

#### Scenario: Taken off its day
- **WHEN** a planned task is unscheduled
- **THEN** it has no day

#### Scenario: Completed
- **WHEN** a planned task is completed
- **THEN** its day is forgotten

### Requirement: The candidates
The candidates for a day SHALL be the clarified open tasks of the context that are not already in the day's plan, the
most urgent first. A task still in the Inbox, a someday task SHALL not be
candidates, nor SHALL a task of another context or a project itself, and only the next actions of a sequential
project SHALL be. A task planned for another day SHALL be a candidate, after all the others however high its priority,
to pull forward, and on its own day it SHALL be in the plan instead.

#### Scenario: Clarified tasks
- **WHEN** a day's candidates are listed
- **THEN** the clarified open tasks are there, the most urgent first

#### Scenario: The Inbox
- **WHEN** a task is still in the Inbox
- **THEN** it is not a candidate until it is clarified

#### Scenario: Already planned
- **WHEN** a task is in the day's plan
- **THEN** it is not a candidate

#### Scenario: A someday task is no candidate
- **WHEN** a task has the someday priority
- **THEN** it is not a candidate

#### Scenario: A sequential project
- **WHEN** a sequential project holds several tasks
- **THEN** only its next action is a candidate

#### Scenario: Planned for another day
- **WHEN** a task is planned for another day
- **THEN** it is a candidate at the bottom, to pull forward

#### Scenario: Another context
- **WHEN** a task is in another context
- **THEN** it never shows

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
Sending a task to someday SHALL take it off its day and give it the someday priority, so it leaves the plan and the
candidates. Dropping a task SHALL take it out of every list, its project too, and forget its day. Deferring a task to
tomorrow SHALL move the same task to the day after the one shown, duplicating nothing.

#### Scenario: Someday
- **WHEN** a planned task is sent to someday
- **THEN** it is off its day, has the someday priority and is no candidate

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

### Requirement: A planned day is an entry
A task planned for a day SHALL have an unticked entry with that date and no block, a dash made for it when it has none, so
the Entries list says when the task is planned, and the card SHALL have no Planned for field. The next entry of a task with
a repeat rule SHALL be that entry.

#### Scenario: Planning makes an entry
- **WHEN** a task with no entries is planned for a day
- **THEN** it has an unticked entry dated that day with no block, and the card has no Planned for field

#### Scenario: An entry that is there is used
- **WHEN** a task with an unticked, undated entry with no block is planned for a day
- **THEN** that entry is given the day and no new one is made

### Requirement: The plan and its entry stay in step
Planning a task, moving it to another day and taking it off its day SHALL keep its planned entry in step, taking it off a
day removing a dash made for it and clearing the date of any other entry. Changing the date of that entry SHALL plan the
task for the new date.

#### Scenario: Moving the plan moves the entry
- **WHEN** a planned task is planned for another day
- **THEN** its entry has the new date

#### Scenario: Taking it off the day
- **WHEN** a task is taken off its day
- **THEN** the dash made for the plan goes, and any other entry keeps its text with no date

#### Scenario: The entry plans the task
- **WHEN** the date of such an entry is changed
- **THEN** the task is planned for that date
