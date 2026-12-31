# navigation Specification

## Purpose

A narrow rail lists the views, and each view shows its first column; the Projects view opens into Miller columns and the
priorities view picks priorities. This spec holds what the window shows when the user moves between views, opens projects and
picks priorities. The user-facing description is in `docs/user-guide.md`, "Finding your way around".

## Requirements

### Requirement: The views
The window SHALL open on the Inbox, and the views on the rail SHALL be the Inbox, Projects, Prios, Today, Calendar, Review,
Reviews, Tags and Settings. Picking a view SHALL clear the selection, and switching context SHALL show the Inbox. Each view
SHALL show its first column: the inbox lists the tasks in no project and the projects list the top-level projects.

#### Scenario: Opening
- **WHEN** the window opens
- **THEN** the Inbox is shown

#### Scenario: The views
- **WHEN** the rail is looked at
- **THEN** it lists the Inbox, Projects, Prios, Today, Calendar, Review, Reviews, Tags and Settings

#### Scenario: Picking a view clears the selection
- **WHEN** a view is picked
- **THEN** the selection is cleared

#### Scenario: Switching context
- **WHEN** the context is switched
- **THEN** the Inbox is shown

#### Scenario: The first columns
- **WHEN** the Inbox and the Projects are shown
- **THEN** the inbox lists the tasks in no project and the projects list the top-level projects

### Requirement: Opening projects
Picking Projects SHALL show no project yet, opening a project SHALL show the Projects view and open it into a column, and
opening the inbox SHALL show the Inbox. Leaving the projects SHALL close the open project. Opening a project's parent SHALL
close the column of a sub-project, deselecting in the first column SHALL close every project, deselecting in a later column
SHALL close the columns beyond its project, and deselecting in the last column SHALL drop the task picked.

#### Scenario: No project at first
- **WHEN** Projects is picked
- **THEN** no project is open

#### Scenario: Opening a project
- **WHEN** a project is opened
- **THEN** the Projects view is shown

#### Scenario: Opening the inbox
- **WHEN** the inbox is opened
- **THEN** the Inbox is shown

#### Scenario: Leaving the projects
- **WHEN** the projects are left
- **THEN** the open project is closed

#### Scenario: Opening more columns
- **WHEN** projects are opened in the Projects view
- **THEN** columns are added

#### Scenario: Opening the parent
- **WHEN** a sub-project's parent is opened
- **THEN** the sub-project's column closes

#### Scenario: Deselecting the first column
- **WHEN** nothing is picked in the first column
- **THEN** every project closes

#### Scenario: Deselecting a later column
- **WHEN** nothing is picked in a later column
- **THEN** the columns beyond its project close

#### Scenario: Deselecting the last column
- **WHEN** nothing is picked in the last column
- **THEN** the task picked is dropped

### Requirement: The card at the end
The column after the last shows a card. No card SHALL be shown while nothing is picked in the Inbox, a project that is opened
SHALL list its children and show no card, and a task that is picked SHALL show its card instead, in the Inbox too. Opening the
project again SHALL deselect the task and show no card. A project SHALL list its tasks before its sub-projects.

#### Scenario: No card in the inbox
- **WHEN** nothing is picked in the Inbox
- **THEN** no card is shown

#### Scenario: An opened project
- **WHEN** a project is opened
- **THEN** it lists its children and shows no card

#### Scenario: A picked task
- **WHEN** a task is picked
- **THEN** its card is shown

#### Scenario: A task picked in the inbox
- **WHEN** a task is picked in the inbox
- **THEN** its card is shown

#### Scenario: Reopening the project
- **WHEN** the project is opened again
- **THEN** the task is deselected and no card is shown

#### Scenario: Tasks before sub-projects
- **WHEN** a project lists its children
- **THEN** its tasks come before its sub-projects, whatever the order they were added in

### Requirement: Showing a task in its project
Going back from the priorities or Today to a task's project SHALL open the project with the task picked, so the siblings show.
A task in no project SHALL be picked in the inbox, a task that does not exist SHALL change nothing and the pick SHALL survive the
next reload.

#### Scenario: Show in Projects
- **WHEN** a task is shown in its project
- **THEN** the project opens with the task picked, so the siblings show

#### Scenario: A task in no project
- **WHEN** a task in no project is shown
- **THEN** it is picked in the inbox

#### Scenario: An unknown task
- **WHEN** a task that does not exist is shown
- **THEN** nothing changes

#### Scenario: The pick survives a reload
- **WHEN** the log is reloaded
- **THEN** the pick stays

### Requirement: Picking priorities
No priority picked SHALL list nothing, and picking one SHALL list its tasks. Picking a second SHALL keep the first, the most
urgent being listed first, and picking a picked one again SHALL drop only that one. Selecting priorities SHALL replace the ones
picked, as a plain click does, selecting a range SHALL pick all of it, as a shift-click does, and a command-click SHALL add. Selecting
nothing SHALL list nothing, and no priority SHALL list the tasks that have none, after the others. The rows SHALL be the
priorities, most urgent first, then no priority.

#### Scenario: None picked
- **WHEN** no priority is picked
- **THEN** nothing is listed

#### Scenario: Picking one
- **WHEN** one priority is picked
- **THEN** its tasks are listed

#### Scenario: Picking a second
- **WHEN** a second priority is picked
- **THEN** the first stays, and the most urgent are listed first

#### Scenario: Picking again
- **WHEN** a picked priority is picked again
- **THEN** it is dropped

#### Scenario: Selecting replaces
- **WHEN** priorities are selected
- **THEN** they replace the ones picked, as a plain click does

#### Scenario: Selecting a range
- **WHEN** a range is selected
- **THEN** all of it is picked, as a shift-click does

#### Scenario: Selecting nothing
- **WHEN** nothing is selected
- **THEN** nothing is listed

#### Scenario: No priority
- **WHEN** no priority is chosen
- **THEN** the tasks that have none are listed after the others

#### Scenario: The rows
- **WHEN** the priorities view is shown
- **THEN** the rows are the priorities, most urgent first, then no priority

#### Scenario: Next actions in the lists
- **WHEN** a priority's tasks are listed
- **THEN** they are next actions unless a project holds them back

#### Scenario: Completing from the list
- **WHEN** a task is completed from the list
- **THEN** it leaves the list

#### Scenario: Priorities add up in the window
- **WHEN** priorities are picked in the window
- **THEN** they add up, and a relaunch still has the priorities on the tasks

#### Scenario: Dropping only that priority
- **WHEN** a picked priority is picked again in the window
- **THEN** only that one is dropped

#### Scenario: The usual modifiers
- **WHEN** priorities are clicked
- **THEN** a plain click replaces the picked ones, a command-click adds, and no priority lists the rest
