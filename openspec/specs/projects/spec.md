# projects Specification

## Purpose

A project is an item that holds other items: the tasks and sub-projects filed in it, in an order the user gives them.
A task and a project are the same kind of item, so a project has everything a task has. This spec holds how items are
filed, nested and put in order, which of them are next actions, what a new item starts with, and how an item is
duplicated, deleted and turned from a task into a project and back. The user-facing description is in
`docs/user-guide.md`, "Projects", "Putting a project's items in order" and "Duplicating, deleting and growing an item".

## Requirements

### Requirement: Filing a task in a project
Filing an open task in an active project SHALL take it out of the Inbox and put it at the end of that project's
tasks, still open. Filing it in another project SHALL move it there, and filing it where it is SHALL change nothing.
Filing into a project that does not exist or is completed, and filing a task that is not open, SHALL be set aside.

#### Scenario: A filed task leaves the Inbox
- **WHEN** a task in the Inbox is filed in a project
- **THEN** it leaves the Inbox and shows in the project, still open

#### Scenario: Filed tasks keep their order
- **WHEN** several tasks are filed in a project
- **THEN** each one joins the end of the project's tasks

#### Scenario: Filed again elsewhere
- **WHEN** a filed task is filed in another project
- **THEN** it is in the other project only

#### Scenario: Filed into a project that is not there
- **WHEN** a task is filed in a project that does not exist or is completed
- **THEN** the task stays where it was

### Requirement: Parallel and sequential projects
A parallel project SHALL offer every one of its open tasks as a next action. A sequential project SHALL offer only
its first open item, so its order is its meaning, and an empty project SHALL offer nothing.

#### Scenario: Parallel
- **WHEN** a parallel project holds several open tasks
- **THEN** every one of them is a next action

#### Scenario: Sequential
- **WHEN** a sequential project holds several open tasks
- **THEN** only the first is a next action

#### Scenario: Empty
- **WHEN** a project holds nothing
- **THEN** it offers no next action

### Requirement: Sub-projects
A project SHALL be nestable in another project of its context, to any depth, and SHALL be made top-level again by
moving it to the top. Nesting a project under itself or under one of its own sub-projects, under a project of another
context or under a project that is not active SHALL be refused, and when events from two devices would make a cycle
the first in replay order SHALL win whatever the arrival order. A sub-project SHALL hand out its next actions as its
parent's, as long as every ancestor lets them through, and an empty sub-project first in a sequential project SHALL
hold back the rest.

#### Scenario: Nested
- **WHEN** a project is nested in another
- **THEN** it is a child of its parent and no longer top-level

#### Scenario: Any depth
- **WHEN** projects are nested several levels deep
- **THEN** each is a child of the one above

#### Scenario: Back to the top
- **WHEN** a sub-project is moved to the top
- **THEN** it is a top-level project again

#### Scenario: Under itself
- **WHEN** a project is nested under itself or under one of its sub-projects
- **THEN** the nesting is refused

#### Scenario: Across contexts
- **WHEN** a project is nested under a project of another context
- **THEN** the nesting is refused

#### Scenario: A cycle from two devices
- **WHEN** two devices nest two projects under each other
- **THEN** the first in replay order wins, whatever the arrival order

#### Scenario: Next actions of the tree
- **WHEN** a project holds a sub-project with open tasks
- **THEN** the sub-project's next actions are the project's own

#### Scenario: An empty sub-project holds back a sequential parent
- **WHEN** an empty sub-project is first in a sequential project
- **THEN** the rest of the project is not offered

### Requirement: Completing a project and moving it
Completing a project SHALL complete its sub-projects and their open tasks, all the way down, and leave its parent
without it. Moving a project to another context SHALL take its whole subtree with it.

#### Scenario: Completed with its subtree
- **WHEN** a project holding a sub-project with open tasks is completed
- **THEN** the sub-project and every open task in both are completed

#### Scenario: Moved with its subtree
- **WHEN** a project is moved to another context
- **THEN** its sub-projects and tasks go with it

### Requirement: Putting the items in order
Move Up and Move Down SHALL move an item one place in the project it is in, as one step to undo, and SHALL write
nothing at either end, for an item in no project or for an item that is not open. The first open item of a sequential
project in its new order SHALL be the next action, and a copy of the project SHALL keep the order of its source.

#### Scenario: Moved down
- **WHEN** an item that is not last is moved down
- **THEN** it swaps with the one after it

#### Scenario: Moved up
- **WHEN** an item that is not first is moved up
- **THEN** it swaps with the one before it

#### Scenario: Past the end
- **WHEN** the first item is moved up or the last is moved down
- **THEN** nothing is written

#### Scenario: A loose item
- **WHEN** an item filed in no project is moved
- **THEN** nothing is written

#### Scenario: The next action follows the order
- **WHEN** the first step of a sequential project is moved down
- **THEN** the step that is now first is the next action, after a relaunch too

### Requirement: What a new item starts with
A task captured into a project, or started in its column, SHALL start with the priority and the estimate of the
nearest project above it that has each, found apart. A task in no project SHALL start with neither. A new top-level
project SHALL start with the priority and estimate set in the settings (none to begin with, and a context may have
its own), and a new sub-project with neither. The quick-capture syntax SHALL beat what is inherited.

#### Scenario: A task takes its project's
- **WHEN** a task is captured into a project that has a priority and an estimate
- **THEN** the task has that priority and that estimate

#### Scenario: The nearest project that has one
- **WHEN** a task is captured into a project with nothing set, inside a project that has a priority
- **THEN** the task has the outer project's priority

#### Scenario: No project
- **WHEN** a task is captured into the Inbox
- **THEN** it has neither a priority nor an estimate

#### Scenario: A top-level project
- **WHEN** a top-level project is created while the settings give new projects a priority and an estimate
- **THEN** the project has them

#### Scenario: A sub-project
- **WHEN** a sub-project is created
- **THEN** it has neither

#### Scenario: Quick capture wins
- **WHEN** a task is captured into a project with the quick-capture tags `!b 10m`
- **THEN** the task has those, not the project's

### Requirement: Duplicating an item
Duplicate SHALL make a new open item in the same project with the same title, notes, priority, estimate, due date,
tags and repeat, and for a project a copy of every task and sub-project in it that was not given up, all open. The
copy SHALL NOT be planned for any day and SHALL NOT copy a delegation or logged time, and the original SHALL be left
as it was. A completed item can be copied, and the copy is open. The copies in a project get IDs worked out from the
copy, so devices agree, and the same event twice SHALL make one copy.

#### Scenario: The copy has the same card
- **WHEN** a task is duplicated
- **THEN** the copy is an open task in the same project with the same title, notes, priority and estimate

#### Scenario: What the copy has
- **WHEN** a task with a due date, tags and a repeat is duplicated
- **THEN** the copy has the due date, the tags and the repeat

#### Scenario: Not planned
- **WHEN** a task planned for a day, with a delegation, is duplicated
- **THEN** the copy has neither, and the original keeps its day

#### Scenario: A project's copy
- **WHEN** a project is duplicated
- **THEN** the copy holds a copy of each task and sub-project that was not given up, all open

#### Scenario: Duplicated twice
- **WHEN** the same duplication arrives twice
- **THEN** one copy is made

### Requirement: Deleting an item for good
Delete Permanently SHALL forget an open or completed task or project with everything that was set on it, and a
project with its sub-projects and every task in them, open or completed. A deleted item SHALL stay deleted: capturing
it again, reopening it or an event after it SHALL NOT bring it back. A task or project that does not exist SHALL be
refused.

#### Scenario: A task is forgotten
- **WHEN** an open task is deleted
- **THEN** it leaves its project and every other list

#### Scenario: A project goes with its contents
- **WHEN** a project is deleted
- **THEN** its sub-projects and every task in them go too

#### Scenario: It stays deleted
- **WHEN** an event for a deleted task arrives afterwards
- **THEN** the task is not brought back

### Requirement: Growing a task into a project and back
Add Tasks SHALL make a task a parallel project, the same item, keeping its title, notes, context and day created,
and a task filed in a project SHALL become a sub-project at the place it had. Turn into Task SHALL make a project
with nothing open in it a task again, in the same place, with what was set on it, and SHALL be refused for a project
with an open task or sub-project in it.

#### Scenario: A task becomes a project
- **WHEN** a task is made a project
- **THEN** it is the same item, now a parallel project with its title, notes and context

#### Scenario: A filed task becomes a sub-project
- **WHEN** a task filed in a project is made a project
- **THEN** it is a sub-project at the place it had

#### Scenario: A project becomes a task
- **WHEN** a project with nothing in it is turned into a task
- **THEN** it is a task in its parent again, with what was set on it

#### Scenario: A project with something in it
- **WHEN** a project with an open task in it is turned into a task
- **THEN** the change is refused
