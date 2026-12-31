# calendar-view Specification

## Purpose

The Calendar view shows days and what is on them for the context shown: a list of days marked with the tasks planned,
due and to follow up on each, and the tasks of the day picked. It only shows; rescheduling and deciding are done in
Today and Review. This spec holds the calendar's days and entries. The user-facing description is in `docs/user-guide.md`,
"Calendar".

## Requirements

### Requirement: The days
The calendar SHALL list the number of days asked for in a row from the first, and no days, or a negative number of
them, SHALL be an empty list. The window's calendar SHALL list 60 days before today, today and 365 days after, marked
where tasks are, and SHALL follow the clock when a day passes. The rail SHALL have it between Today and Review.

#### Scenario: A run of days
- **WHEN** a number of days is asked for
- **THEN** that many days are listed in a row from the first

#### Scenario: No days
- **WHEN** no days, or a negative number of them, are asked for
- **THEN** the list is empty

#### Scenario: The rail
- **WHEN** the rail is looked at
- **THEN** the calendar is between Today and Review

#### Scenario: The days around today
- **WHEN** the calendar is shown
- **THEN** it lists 60 days before today, today and 365 days after, marked where tasks are

#### Scenario: The days follow the clock
- **WHEN** a day passes
- **THEN** the days follow the clock

### Requirement: The marks
A day SHALL show how many tasks are planned for it and how many are due on it, hard or target, counted apart even on the
same day; a day with nothing planned or due SHALL have no marks. Days outside the list SHALL not be counted, and another
context's tasks SHALL leave the days alone. A completed or dropped task SHALL leave its days, and a task moved to
another day SHALL be counted on the new one only.

#### Scenario: No marks
- **WHEN** nothing is planned or due on a day
- **THEN** it has no marks

#### Scenario: Planned
- **WHEN** tasks are planned for a day
- **THEN** it shows how many

#### Scenario: Due
- **WHEN** tasks are due on a day, hard or target
- **THEN** it shows how many

#### Scenario: Planned and due apart
- **WHEN** a day has both
- **THEN** they are counted apart

#### Scenario: Days outside the list
- **WHEN** a task is on a day outside the list
- **THEN** it is not counted

#### Scenario: Another context's tasks
- **WHEN** a task belongs to another context
- **THEN** it leaves the days alone and leaves no marks

#### Scenario: Completed and dropped tasks
- **WHEN** a task is completed or dropped
- **THEN** it leaves its days

#### Scenario: A task moved to another day
- **WHEN** a task is moved to another day
- **THEN** it is counted on the new one only

#### Scenario: Marks through a relaunch
- **WHEN** tasks are planned or due and the app is relaunched
- **THEN** the days that have them are still marked

#### Scenario: Completing takes the marks away
- **WHEN** a task is completed
- **THEN** its marks go

### Requirement: Follow-up days
A delegation's follow-up day SHALL be marked on the calendar without planning the task, and a delegation with no
follow-up day SHALL mark nothing. The day SHALL list the task as a follow-up, not as planned, and a task that is also due
that day SHALL be listed once.

#### Scenario: The follow-up day is marked
- **WHEN** a waiting task has a follow-up day
- **THEN** it is marked, without planning the task

#### Scenario: No follow-up day
- **WHEN** a delegation has no follow-up day
- **THEN** nothing is marked

#### Scenario: Listed as a follow-up
- **WHEN** the follow-up day is looked at
- **THEN** the task is listed as a follow-up, not as planned

#### Scenario: Due as well
- **WHEN** a task is also due on its follow-up day
- **THEN** it is listed once

### Requirement: What a day lists
A day SHALL list the tasks planned for it in plan order, then the tasks due on it but planned for none; a task planned
and due on the day SHALL be listed once, as both, and one planned for the day but due on another SHALL not be shown as due.
Another context's tasks SHALL not be listed, a day with nothing SHALL list nothing, and the counts SHALL leave out the
items that are not wanted, a day with only such items no longer being marked.

#### Scenario: Nothing on the day
- **WHEN** a day has nothing
- **THEN** it lists nothing

#### Scenario: In plan order
- **WHEN** tasks are planned for a day
- **THEN** they come in plan order

#### Scenario: Due but not planned
- **WHEN** a task is due on the day but planned for none
- **THEN** it is listed after the planned ones

#### Scenario: Planned and due
- **WHEN** a task is planned and due on the day
- **THEN** it is listed once, as both

#### Scenario: Due on another day
- **WHEN** a task planned for the day is due on another
- **THEN** it is not shown as due

#### Scenario: Other contexts are not listed
- **WHEN** a task belongs to another context
- **THEN** it is not listed

#### Scenario: A due task is listed once
- **WHEN** a task is due that day and also a follow-up
- **THEN** it is listed once

#### Scenario: Unwanted items
- **WHEN** items are not wanted
- **THEN** the planned and due counts leave them out

#### Scenario: Only unwanted items
- **WHEN** a day has only items that are not wanted
- **THEN** it is no longer marked

### Requirement: Picking a day
No day SHALL be picked at first and the list of tasks SHALL be empty. Picking a day SHALL list its tasks and the keyboard
SHALL walk through them, picking another day SHALL drop the selection, and the day SHALL stay picked when the rail comes
back to the calendar. The next column SHALL list all the tasks of the day, planned first and then due, and clicking a
task SHALL open its card in the column after.

#### Scenario: No day at first
- **WHEN** the calendar is first shown
- **THEN** no day is picked and the list of tasks is empty

#### Scenario: A day is picked
- **WHEN** a day is picked
- **THEN** its tasks are listed and the keyboard walks through them

#### Scenario: Another day
- **WHEN** another day is picked
- **THEN** the selection is dropped

#### Scenario: The day stays picked
- **WHEN** the rail comes back to the calendar
- **THEN** the day stays picked

#### Scenario: The next column
- **WHEN** a day is picked
- **THEN** the next column lists all the tasks of that day, planned first and then due

#### Scenario: Opening a card
- **WHEN** a task is clicked
- **THEN** its card opens in the column after, and another day lists other tasks

#### Scenario: A day with nothing in the window
- **WHEN** a day with nothing is picked
- **THEN** it lists nothing

### Requirement: Changes while a day is picked
A task completed from the list SHALL leave the day and its marks. Planning a task for the picked day SHALL put it in the
list. Doing a task today SHALL plan it for today whichever day is shown, and doing several SHALL plan each of them for
today. Doing a task on another day offered by the Do menu SHALL plan it for that day, whichever day is shown.

#### Scenario: A completed task leaves
- **WHEN** a task is completed from the list
- **THEN** it leaves the day, and its marks

#### Scenario: Planning puts it in the list
- **WHEN** a task is planned for the picked day
- **THEN** it is in the list

#### Scenario: Doing a task today
- **WHEN** a task is done today
- **THEN** it is planned for today whichever day is shown

#### Scenario: Doing several tasks today
- **WHEN** several tasks are done today
- **THEN** each is planned for today

#### Scenario: Doing a task on a later day
- **WHEN** a task is done on one of the days the Do menu offers after today
- **THEN** it is planned for that day whichever day is shown, with no time of its own

### Requirement: The Do menu offers the coming days
A task's context menu in the Projects and Priorities views SHALL have a Do submenu in place of the Do Today entry. It SHALL list
Today first, Tomorrow next, then each following day by its weekday and date, up to a week from today, which is the last
entry. The days SHALL count from today, whatever day the Today view shows. Choosing a day SHALL plan the task, or every
task selected together when the row is among them, for that day.

#### Scenario: The days offered
- **WHEN** the Do submenu is opened
- **THEN** it lists Today, Tomorrow and each following day to seven days from today, in that order, the last being a week away

#### Scenario: Counting from today
- **WHEN** the Do submenu is opened with another day shown in Today
- **THEN** its days still count from today

#### Scenario: Several selected
- **WHEN** a day is chosen from the Do submenu of a task that is among several selected together
- **THEN** every selected task is planned for that day
