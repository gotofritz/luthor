# bulk-edit Specification

## Purpose

Several tasks selected together are edited as one: their card shows a value only where all of them agree, and setting a
field gives it to every task as one step to undo. This spec holds what the bulk card shows and does. The user-facing
description is in `docs/guide.md`, "Editing several tasks at once".

## Requirements

### Requirement: The selection
Selecting several tasks SHALL hold them all, with no single task selected, picking one SHALL be the ordinary selection,
and selecting a task on its own SHALL end the bulk selection. A task that leaves the list SHALL leave the selection. With
fewer than two tasks selected there SHALL be no bulk card.

#### Scenario: Several selected
- **WHEN** several tasks are selected
- **THEN** all of them are held, and no single task is selected

#### Scenario: One selected
- **WHEN** one task is picked
- **THEN** it is the ordinary selection, and there is no bulk card

#### Scenario: A task leaves
- **WHEN** a selected task leaves the list
- **THEN** it leaves the selection

### Requirement: What the card shows
A value SHALL show only where all the selected tasks agree, and the tags all of them carry SHALL be apart from the ones
only some carry. The mode SHALL show only where all agree.

#### Scenario: Agreement
- **WHEN** the selected tasks have different priorities
- **THEN** the priority shows no value, and shows one where they all agree

#### Scenario: Common tags
- **WHEN** some tags are carried by all and some by a few
- **THEN** the card shows them apart

### Requirement: Applying an edit
Setting a field SHALL apply it to every selected task as one step to undo. The project, due date, tags, scheduled day,
repeat, mode and a note SHALL be applied this way. Removing a tag SHALL take it off the tasks that carry it, a mode other
than series SHALL stop the repeat of the tasks it is set on, and a repeat set on tasks with no due date SHALL count from
when they are done.

#### Scenario: Every field at once
- **WHEN** a project, a due date and tags are set
- **THEN** they are applied to every task, and Undo is one step

#### Scenario: A mode
- **WHEN** a mode is set
- **THEN** every task has it, in one step to undo

#### Scenario: A mode stops a repeat
- **WHEN** a mode other than series is set on repeating tasks
- **THEN** their repeat stops

#### Scenario: Removing a tag
- **WHEN** a tag is removed
- **THEN** it comes off the tasks that carry it

#### Scenario: A repeat with no due date
- **WHEN** a repeat is set on tasks with no due date
- **THEN** it counts from when they are done

### Requirement: Dropping and deleting several
Dropping several tasks SHALL drop all of them, and Undo SHALL bring them back together. Deleting several SHALL delete all
of them.

#### Scenario: Dropping all
- **WHEN** several selected tasks are dropped
- **THEN** all are dropped, and Undo brings them back together

#### Scenario: Deleting all
- **WHEN** several selected tasks are deleted
- **THEN** all are deleted
