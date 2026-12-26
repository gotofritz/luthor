# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
