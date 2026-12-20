# search-and-filter Specification

## Purpose

The search box and the Tags, Priority and Dates filters narrow the lists on screen. A filter is a way of looking: it is
never written to the log, it is gone on another view and after a relaunch, and it never changes what a task is. This
spec holds what each part of a filter keeps, how they combine, and what the views do with a filter. The user-facing
description is in `docs/guide.md`, "Searching and filtering".

## Requirements

### Requirement: What a filter keeps
With no filter every open task of the context SHALL be kept and nothing of another context. A tag SHALL keep the tasks
that carry it and several tags the tasks that carry any of them, a priority the tasks that have it and several the tasks
that have any of them, no priority being one. A text SHALL keep the tasks whose title or notes contain it, whatever the
case, and a text of only spaces SHALL keep every task and not count as a filter. A project SHALL keep its tasks and those
of its sub-projects, a planned day the tasks planned for it, and a mode the tasks in it, a task with a repeat rule being
in multiple mode. Nothing completed SHALL be kept.

#### Scenario: No filter
- **WHEN** no filter is set
- **THEN** every open task of the context is kept, and nothing of another context

#### Scenario: A tag
- **WHEN** a tag is set
- **THEN** the tasks that carry it are kept

#### Scenario: Several tags
- **WHEN** several tags are set
- **THEN** the tasks that carry any of them are kept

#### Scenario: Priorities
- **WHEN** several priorities are set, no priority being one
- **THEN** the tasks that have any of them are kept

#### Scenario: Text
- **WHEN** a text is set
- **THEN** the tasks whose title or notes contain it are kept, whatever the case

#### Scenario: Only spaces
- **WHEN** the text is only spaces
- **THEN** every task is kept and it is not a filter

#### Scenario: A project
- **WHEN** a project is set
- **THEN** its tasks and those of its sub-projects are kept

#### Scenario: A mode
- **WHEN** a mode is set
- **THEN** the tasks in it are kept, a task with a repeat rule being in multiple mode

### Requirement: Dates
A due range SHALL keep the tasks due that way, counted from today, with overdue and today told apart from the days after,
and a deadline SHALL keep the tasks due on that day or before, of either kind. A due range SHALL narrow by today's date.

#### Scenario: A due range
- **WHEN** a due range is set
- **THEN** the tasks due that way are kept, counted from today

#### Scenario: Overdue and today
- **WHEN** the due ranges are used
- **THEN** overdue and today are told apart from the days after

#### Scenario: A deadline
- **WHEN** a deadline day is set
- **THEN** the tasks due on that day or before are kept

### Requirement: Filters combine
The parts of a filter SHALL combine: a task has to pass every one, any of several tags or priorities passing for its part.
A filter that nothing passes SHALL keep nothing. Toggling a tag, a priority or a due range SHALL set it, and toggling it
again drop it. The filter SHALL be on once something is set, and a deleted tag SHALL leave it.

#### Scenario: Both have to match
- **WHEN** a tag and a priority are set
- **THEN** a task has to pass both

#### Scenario: Nothing passes
- **WHEN** a filter is set that no task passes
- **THEN** nothing is kept

#### Scenario: Toggling
- **WHEN** a tag is toggled twice
- **THEN** it is set and then dropped

#### Scenario: A deleted tag
- **WHEN** a tag in the filter is deleted
- **THEN** it leaves the filter

### Requirement: Filtering the candidates
A filter SHALL narrow the candidates of Today and leave the plan alone: without a filter the plan is in the suggested
order, a tag, a priority, a project or a deadline keep the candidates that pass, and the tasks planned for the day SHALL
stay in the plan whatever the filter. Switching context SHALL drop the filter.

#### Scenario: The candidates narrow
- **WHEN** a tag is set in Today
- **THEN** only the candidates that carry it stay, in the suggested order

#### Scenario: The plan stays
- **WHEN** a filter is set in Today
- **THEN** the tasks planned for the day stay in the plan

#### Scenario: A context switch
- **WHEN** another context is shown
- **THEN** the filter is dropped

### Requirement: Projects and filters
A project SHALL be shown when its own title or notes match the text, or when a task in it, at any depth, passes, and
hidden when neither it nor anything in it passes. Tasks and projects that match on their own SHALL be listed in the order
they were captured, and a project that only holds a match SHALL not be listed as a result. With no filter every project
SHALL be shown.

#### Scenario: Its own text
- **WHEN** a project's own title matches the text
- **THEN** it is shown

#### Scenario: A task in it passes
- **WHEN** a task at any depth in a project passes
- **THEN** the project is shown

#### Scenario: A project nothing passes
- **WHEN** neither a project nor anything in it passes
- **THEN** it is hidden

### Requirement: The views
A search SHALL narrow the Inbox, the top level of the projects (keeping a project when a task deep inside it matches), a
project's column, the Prios list, the tasks of a tag and the tasks of the calendar day; clearing it SHALL bring every item
back. Only the views that list tasks SHALL be filtered. Going to another view of the rail SHALL drop the filter, choosing
the view already shown or opening a project in Projects SHALL keep it, and picking another day of the Calendar SHALL keep
it. Nothing SHALL be written to the log.

#### Scenario: The Inbox
- **WHEN** a text is searched in the Inbox
- **THEN** only the matching tasks are listed

#### Scenario: Projects
- **WHEN** a text is searched in Projects
- **THEN** the top level keeps a project when a task deep inside it matches

#### Scenario: Cleared
- **WHEN** the filter is cleared
- **THEN** every item is back

#### Scenario: Another view
- **WHEN** another view is shown
- **THEN** the filter is dropped

#### Scenario: Not saved
- **WHEN** a search narrows Projects and the app is relaunched
- **THEN** nothing was written and the filter is gone

### Requirement: The results column
While a filter is set, the first column of the Projects SHALL be a results column listing every task and project that
matches, at any depth, each saying where it is filed. Picking a task SHALL open its project path in the columns and
select it, keeping the filter. With no filter there SHALL be no results column. The Calendar SHALL list only the days with
a match, counting the matches only.

#### Scenario: Listed
- **WHEN** a text is searched in Projects
- **THEN** a results column lists every match, not a project that only holds one

#### Scenario: Where it is filed
- **WHEN** results are listed
- **THEN** each says where it is filed

#### Scenario: A result is picked
- **WHEN** a task in the results is picked
- **THEN** its project path opens in the columns and it is selected, keeping the filter

#### Scenario: No results column without a filter
- **WHEN** nothing is searched for
- **THEN** there is no results column

#### Scenario: The Calendar
- **WHEN** a filter is set in the Calendar
- **THEN** only the days with a match are listed

### Requirement: Finding a task by ID
Text written `id:` and the start of an ID SHALL keep the open tasks whose ID starts so, whatever the case, while an ID not
written with `id:` SHALL be just text. An ID prefix SHALL still have to pass the other parts of the filter. Find Task by
ID SHALL find open, completed and dropped tasks and projects in any context, ignoring case and blanks, and a blank or
unknown prefix SHALL find nothing.

#### Scenario: An ID prefix
- **WHEN** "id:" and the start of an ID is searched
- **THEN** the open tasks whose ID starts so are kept

#### Scenario: A bare ID
- **WHEN** an ID is searched without id:
- **THEN** it is just text

#### Scenario: Find by ID
- **WHEN** Find Task by ID is used
- **THEN** it finds open, completed and dropped items in any context

#### Scenario: An unknown prefix
- **WHEN** the prefix is blank or unknown
- **THEN** nothing is found
