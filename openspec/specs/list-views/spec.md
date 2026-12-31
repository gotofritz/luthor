# list-views Specification

## Purpose

The lists of tasks on screen can be shown in different ways: with columns turned on and off, sorted from the header,
limited to the completed or the future tasks a window reaches, and resized. All of it is a way of showing and is never
written to the log; the app keeps it per Mac. This spec holds those choices. The user-facing description is in
`docs/user-guide.md`, "Resizing the columns" and "Finding your way around".

## Requirements

### Requirement: Columns
Every column of a list SHALL be shown to begin with, but the date, which only Prios and Today show. The lists of one view
SHALL share their columns and each view SHALL have its own. A list SHALL start with the columns it was left with, and
each change SHALL be handed on to be kept with every list's columns. The date MAY be turned on in a list of a project,
and a list with a date column SHALL leave Due out of its first cell, which steps through Title and Created.

#### Scenario: Default columns
- **WHEN** no column was changed
- **THEN** every column is shown but the date, which only Prios and Today show

#### Scenario: Views are independent
- **WHEN** a column is turned off in one view
- **THEN** the lists of that view share it, and the other views keep theirs

#### Scenario: Kept columns
- **WHEN** a list starts with columns it was left with
- **THEN** those are its columns

#### Scenario: Changes are handed on
- **WHEN** a column is turned on or off
- **THEN** the change is handed on to be kept, with every list's columns

#### Scenario: The date in a project
- **WHEN** the date is turned on in a list of a project
- **THEN** it is the date column

#### Scenario: The first cell
- **WHEN** a list has a date column
- **THEN** its first cell leaves Due out and steps through Title and Created

### Requirement: Sorting a list
A list SHALL be sorted from the header above it by title, created, due, duration, priority or status, and manual SHALL
keep the order the list has. A title sort SHALL ignore case. Items with no day, due date or duration SHALL come last
either way, and items with no priority SHALL come after C, with someday last. A sort by status SHALL put open before
done ascending and done before open descending, equal ones keeping their order. Each key SHALL have the label of its
header cell.

#### Scenario: Manual
- **WHEN** the list is not sorted
- **THEN** it keeps the order it has

#### Scenario: By title
- **WHEN** it is sorted by title
- **THEN** it is in order ignoring case, either way

#### Scenario: By created
- **WHEN** it is sorted by created
- **THEN** it is oldest first, with those that have no day last either way

#### Scenario: By due
- **WHEN** it is sorted by due date
- **THEN** it is soonest first, with those that have none last either way

#### Scenario: By duration
- **WHEN** it is sorted by duration
- **THEN** it is shortest first, with those that have none last either way

#### Scenario: By priority
- **WHEN** it is sorted by priority
- **THEN** A is first and someday last, with those that have none after C

#### Scenario: By status
- **WHEN** it is sorted by status
- **THEN** open comes before done ascending and done before open descending, equal ones keeping their order

#### Scenario: Labels
- **WHEN** a list is sorted
- **THEN** each key has the label of its header cell

### Requirement: Sorting in each view
A click on a header cell SHALL step through the sorts the list offers. The picked priorities SHALL be one list, sorted
across all of them, and until sorted the list SHALL be grouped by priority, the most urgent first. The first cell SHALL
carry the label of the key while sorted. Each kind of list SHALL cycle its own way.

#### Scenario: Sorted across priorities
- **WHEN** several priorities are picked
- **THEN** they are one list, sorted across all of them

#### Scenario: Grouped by priority
- **WHEN** the list is not sorted
- **THEN** it is grouped by priority, the most urgent first

#### Scenario: The candidates cycle
- **WHEN** the header of the candidates of Today is clicked
- **THEN** it rests on Suggested, then Title and Created, each both ways, then Suggested again

#### Scenario: The label follows the key
- **WHEN** the list is sorted
- **THEN** the first cell is labelled with the key

#### Scenario: A priority's list cycles
- **WHEN** the header of a priority's list is clicked
- **THEN** it has only Title, both ways, and then its own order

#### Scenario: A project's list cycles
- **WHEN** the header of a project's list is clicked
- **THEN** it steps through Title, Created and Due

#### Scenario: Scheduled before due
- **WHEN** tasks are sorted by date
- **THEN** the day a task is scheduled for counts before its due date, and a task with neither comes last

### Requirement: Sorting the plan and the reviews
The plan's tasks SHALL start in the suggested order and the header SHALL sort them by the minutes they count for. The
leftovers from earlier days SHALL be sorted by the same header, Done and Not done apart, and the projects due for review
by their title or the day they were created.

#### Scenario: The plan starts prioritised
- **WHEN** the plan's header sorts the tasks
- **THEN** they start in the suggested order, and sort by the minutes they count for

#### Scenario: Leftovers
- **WHEN** the header sorts
- **THEN** the leftovers from earlier days are sorted by it too

#### Scenario: Done and not done
- **WHEN** a review's header sorts
- **THEN** Done and Not done are sorted apart

#### Scenario: Projects due
- **WHEN** the projects due for review are sorted
- **THEN** it is by their title or the day they were created

### Requirement: A project's tasks
The tasks of the project picked SHALL include those of its sub-projects in one flat list, and SHALL have a list of their
own apart from the inbox's.

#### Scenario: Flattened
- **WHEN** a project is picked
- **THEN** its tasks include those of its sub-projects, in one flat list

#### Scenario: Apart from the inbox
- **WHEN** a project is picked
- **THEN** its tasks have a list of their own, apart from the inbox's

### Requirement: The completed window
A list SHALL list completed tasks only as far back as its window reaches: all (those with no day too), the past day
(today and yesterday), the past 3 days, the past week or none. Open tasks SHALL stay in every case, and completed tasks
SHALL be hidden until a window is chosen. A completion with no day SHALL be listed in the past 3 days afterwards, and
only then. Turning completed tasks on SHALL show all of them and off SHALL hide them.

#### Scenario: All
- **WHEN** the window is all
- **THEN** every completed task is listed, those with no day too

#### Scenario: The past day
- **WHEN** the window is the past day
- **THEN** what was done today and yesterday is listed

#### Scenario: The past 3 days
- **WHEN** the window is the past 3 days
- **THEN** what was done within three days is listed

#### Scenario: The past week
- **WHEN** the window is the past week
- **THEN** what was done within seven days is listed

#### Scenario: None
- **WHEN** the window is none
- **THEN** no completed task is listed

#### Scenario: Open tasks stay
- **WHEN** a window is chosen
- **THEN** the open tasks stay in every case

#### Scenario: Hidden until chosen
- **WHEN** no window has been chosen
- **THEN** completed tasks are hidden, and choosing one shows them

#### Scenario: Show completed
- **WHEN** completed tasks are turned on or off
- **THEN** all of them are shown or hidden

#### Scenario: Dated completions
- **WHEN** a completion with no day is dated
- **THEN** it is listed in the past 3 days, and only then

### Requirement: The completed window of each view
Each view SHALL keep its own completed window and remember it when shown again, the other views keeping theirs. The inbox
and the projects SHALL keep theirs apart, and all the columns of the projects SHALL be one view. Completed tasks listed
SHALL not be next actions. A choice SHALL be reported for the app to keep, with every view's, and none SHALL not be kept,
being the default. A view SHALL start with the choice it was kept with, and only the lists that can show completed tasks
SHALL offer a window.

#### Scenario: Hidden in a view
- **WHEN** no window is chosen in a view
- **THEN** completed tasks are hidden there

#### Scenario: All in a project
- **WHEN** all is chosen in a project
- **THEN** the completed tasks of the project and its sub-projects follow the open ones

#### Scenario: A loose task
- **WHEN** a task is in no project
- **THEN** it is not listed in a project

#### Scenario: A window narrows them
- **WHEN** a window is chosen
- **THEN** it narrows the completed tasks to the days chosen

#### Scenario: Not next actions
- **WHEN** completed tasks are listed
- **THEN** they are not next actions

#### Scenario: Other views keep theirs
- **WHEN** a window is chosen in one view
- **THEN** the other views keep theirs

#### Scenario: Each view remembers
- **WHEN** a view is shown again
- **THEN** it has the window it had

#### Scenario: The inbox and the projects
- **WHEN** a window is chosen in the inbox
- **THEN** the projects keep theirs

#### Scenario: The choice is reported
- **WHEN** a window is chosen
- **THEN** it is reported for the app to keep, with every view's

#### Scenario: None is not kept
- **WHEN** none is chosen
- **THEN** it is not kept, being the default

#### Scenario: A kept choice
- **WHEN** a view starts
- **THEN** it has the choice it was kept with

#### Scenario: The columns of the projects
- **WHEN** a window is chosen in a column of the projects
- **THEN** all the columns of the projects share it

#### Scenario: Which lists offer a window
- **WHEN** the lists are looked at
- **THEN** only those that can show completed tasks offer one

### Requirement: The future window
A list SHALL list the tasks dated as far ahead as its window reaches, by the sooner of due and scheduled: all, 1 day
(by tomorrow), 1 week, 1 month, or none (nothing dated after today). Tasks with no date SHALL stay. A list SHALL show
every task until a window is chosen, each view SHALL keep its own and tell the app when one changes, and a window given at
start SHALL be kept.

#### Scenario: All the future
- **WHEN** the window is all
- **THEN** every task is listed

#### Scenario: One day
- **WHEN** the window is 1 day
- **THEN** what is dated by tomorrow is listed, the sooner of due and scheduled counting

#### Scenario: One week
- **WHEN** the window is 1 week
- **THEN** what is dated within seven days is listed

#### Scenario: One month
- **WHEN** the window is 1 month
- **THEN** what is dated within a month is listed

#### Scenario: No future
- **WHEN** the window is none
- **THEN** no task dated after today is listed, and those with no date stay

#### Scenario: The default future window
- **WHEN** no window is chosen
- **THEN** every task is listed

#### Scenario: A future window for each view
- **WHEN** a window is chosen in a view
- **THEN** that view keeps it and tells the app

#### Scenario: A future window at start
- **WHEN** a window is given at start
- **THEN** it is kept

### Requirement: Column widths
A column SHALL have its usual width until it is resized and keep the width it was dragged to, no other changing. In the
priorities view the priority column and the list SHALL keep separate widths. A width SHALL be held between a sliver and a
screen, a column with a minimum SHALL not be dragged narrower than it, and a narrower width kept from before SHALL show
at the minimum, a wider one being kept. Resetting a column SHALL give it its usual width back. Each change SHALL be
handed on to be kept, and widths kept before SHALL be the ones it starts with.

#### Scenario: The usual width
- **WHEN** a column has not been resized
- **THEN** it has its usual width

#### Scenario: A width belongs to a column
- **WHEN** a column is dragged
- **THEN** it keeps the width, and no other column changes

#### Scenario: Clamped
- **WHEN** a width is set
- **THEN** it is held between a sliver and a screen

#### Scenario: A minimum holds a drag
- **WHEN** a column with a minimum is dragged narrower
- **THEN** it stays at the minimum

#### Scenario: A minimum holds a kept width
- **WHEN** a narrower width was kept before
- **THEN** it shows at the minimum, and a wider one is kept

#### Scenario: Resetting
- **WHEN** a column is reset
- **THEN** it has its usual width back

#### Scenario: Widths are kept
- **WHEN** a width changes
- **THEN** it is handed on to be kept, and widths kept before are the ones it starts with

#### Scenario: The priorities view
- **WHEN** a column is resized in the priorities view
- **THEN** the priority column and the list keep separate widths

### Requirement: Fitting a column
Fitting SHALL give a column the width of its widest title plus the cells its rows show, held between a sliver and a
screen and no wider than the most a fitted column takes. It SHALL stay that width until the column is resized, and a
dragged width SHALL win over the fitted one. A double click SHALL toggle between the fitted width and the usual one,
fit a dragged column, and with nothing to fit give the usual width back.

#### Scenario: The widest title of a project
- **WHEN** a project's column is fitted
- **THEN** the widest title is the longest of its tasks and sub-projects

#### Scenario: The widest title of the inbox
- **WHEN** the inbox is fitted
- **THEN** the widest title is the longest of its tasks

#### Scenario: The fitted width
- **WHEN** a list is fitted
- **THEN** the cells its rows show are added to the width of its title

#### Scenario: A maximum
- **WHEN** a very long title is fitted
- **THEN** it is no wider than the most a fitted column takes

#### Scenario: Fitted until resized
- **WHEN** a column has been fitted
- **THEN** it is that width until it is resized

#### Scenario: Dragged wins
- **WHEN** a column was both fitted and dragged
- **THEN** the dragged width wins

#### Scenario: A fitted width is clamped
- **WHEN** a width is fitted
- **THEN** it is held between a sliver and a screen

#### Scenario: A double click toggles
- **WHEN** a column is double clicked
- **THEN** it toggles between the fitted width and the usual one

#### Scenario: A double click on a dragged column
- **WHEN** a dragged column is double clicked
- **THEN** it is fitted

#### Scenario: Nothing to fit
- **WHEN** a column with nothing to fit is double clicked
- **THEN** it gets the usual width back
