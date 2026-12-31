# weekly-review Specification

## Purpose

The weekly review keeps projects from going stale: the projects whose review is due are listed, the longest overdue
first, and each is marked reviewed once it has been looked at. This spec holds when a project is due, how its interval
and next review day are chosen, and what dropping a project means. The user-facing description is in `docs/user-guide.md`,
"Reviews". The events are `ReviewDefaultSet`, `ReviewIntervalSet`, `ReviewDateSet`, `TaskReviewed` and
`ReviewDatesRestored`.

## Requirements

### Requirement: When a project is due
A project SHALL be reviewed weekly unless told otherwise, counting from the day it was created, and a project created
before the day was kept SHALL be due at once. The projects due SHALL be those whose next review is today or has passed,
the longest overdue first and in creation order on the same day, of one context only. A sub-project SHALL be left out
unless it was given a review day, and completed and dropped projects SHALL not be listed.

#### Scenario: Weekly by default
- **WHEN** a project has just been created
- **THEN** it is due a week after the day it was created, and nothing is due before that

#### Scenario: No creation day
- **WHEN** a project was created before the day was kept
- **THEN** it is due at once

#### Scenario: Oldest first
- **WHEN** several projects are due
- **THEN** the one with the earlier review comes first, whatever the order they were created in

#### Scenario: Sub-projects
- **WHEN** a sub-project has no review day of its own
- **THEN** it is not listed by itself

#### Scenario: One context
- **WHEN** projects of another context are due
- **THEN** they are not listed

### Requirement: Marking a project reviewed
Marking a project reviewed SHALL write one event for the day, set the next review to the day reviewed plus the interval,
leave the list and pick the next project, and reviewing it again the same day SHALL write nothing. A project whose
review is off can still be marked, a project not active SHALL be refused, and a chosen next review that is due SHALL be
cleared by reviewing. With no project picked it SHALL write nothing.

#### Scenario: The next review
- **WHEN** a project is marked reviewed
- **THEN** its next review is the day reviewed plus the interval, and it is due again then

#### Scenario: Leaves the list
- **WHEN** the project picked is marked reviewed
- **THEN** it leaves the list and the next project is picked, after a relaunch too

#### Scenario: Marked twice
- **WHEN** a project is marked reviewed again the same day
- **THEN** nothing is written

#### Scenario: Nothing picked
- **WHEN** no project is picked
- **THEN** marking writes nothing

### Requirement: How often
The default interval SHALL be a number of days for all projects, an interval of no days or fewer SHALL mean review off,
and with the default off no project SHALL have a next review. A project's own interval SHALL beat the default,
clearing it SHALL fall back, a project can be off while the default is on and on while it is off, and changing an
interval SHALL change the next review day at once. The interval a project has SHALL write nothing, and one for a
project that is not active SHALL be ignored.

#### Scenario: The default
- **WHEN** the default interval is not set
- **THEN** it is weekly

#### Scenario: Its own interval
- **WHEN** a project has an interval of its own
- **THEN** it beats the default, and clearing it falls back

#### Scenario: Off
- **WHEN** review is turned off for everything
- **THEN** the list is empty, and a relaunch keeps it off

#### Scenario: Left out
- **WHEN** one project's review is off
- **THEN** it is left out while the others stay in

### Requirement: Choosing the next review day
A chosen next review SHALL replace the day worked out and keep the interval, choosing again SHALL replace it in
whichever order the events arrive, and it SHALL keep the project out of the list until then. Reviewing SHALL count from
the day reviewed again and drop the chosen day, a day chosen after a review SHALL stand, and with review off a chosen
day SHALL NOT be a next review.

#### Scenario: Left out until the day
- **WHEN** a next review day is chosen
- **THEN** the project leaves the list until that day, and a relaunch keeps that

#### Scenario: Counted from the day reviewed
- **WHEN** a project with a chosen day is reviewed
- **THEN** its next review counts from the day reviewed, not from the day chosen

#### Scenario: Chosen again
- **WHEN** two days are chosen in either order
- **THEN** the later event wins

### Requirement: The list and the project picked
The Reviews view SHALL list the projects due whichever view is shown, pick the first, list all its tasks, those of its
sub-projects too, and capture a new task into the project picked. Picking another SHALL list its tasks and clear the
selection. The tasks of a sequential project it holds back SHALL be listed but not be next actions. With no project
due, nothing SHALL be picked and a new task SHALL go to the Inbox.

#### Scenario: The first is picked
- **WHEN** the view is opened with projects due
- **THEN** the first is picked, with its tasks shown to work on in place

#### Scenario: Nothing due
- **WHEN** no project is due
- **THEN** nothing is picked and a new task goes to the Inbox

#### Scenario: A task for the project
- **WHEN** a task is captured with a project picked
- **THEN** it is filed in that project

### Requirement: Dropping a project
Dropping a project SHALL give it up: it and the tasks and sub-projects open in it SHALL leave the lists, the review and
the candidates, hand out no next actions, be listed as dropped, and nothing SHALL be deleted. A dropped project's review
days SHALL be ignored, and reopening it SHALL bring back what its drop took along. Dropping a project that is not open
SHALL be refused.

#### Scenario: Dropped
- **WHEN** a project is dropped
- **THEN** it and what is open in it leave the lists and the review, and it is listed as dropped

#### Scenario: No next actions
- **WHEN** a project is dropped
- **THEN** it and its sub-projects hand out no next actions, and its tasks are not candidates

#### Scenario: Reopened
- **WHEN** a dropped project is reopened
- **THEN** what its drop took along comes back
