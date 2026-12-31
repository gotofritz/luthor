# tags Specification

## Purpose

A tag is a label a context gives to its tasks. The Tags view lists a context's tags with how many open tasks each has,
and the tasks that carry the one picked. This spec holds what a tag is, how it is made, put on and taken off a task, and
what deleting one does. The user-facing description is in `docs/user-guide.md`, "Tags". Filtering by tag is in
`search-and-filter`.

## Requirements

### Requirement: A tag belongs to a context
A tag SHALL belong to the context it was created in, in creation order, and the same name in two contexts SHALL be two
different tags, each listing only its own context's tasks. A tag created twice SHALL stay one, and a tag in a context
that does not exist SHALL be ignored. Names SHALL be found ignoring case, and an at sign and the space around it SHALL
not be part of the name. A blank name, or an at sign alone, SHALL be refused, and so SHALL a name the context has already,
in any case.

#### Scenario: In its context
- **WHEN** a tag is created in a context
- **THEN** it belongs to that context, in creation order

#### Scenario: The same name twice
- **WHEN** two contexts have a tag of the same name
- **THEN** they are two different tags

#### Scenario: Created twice
- **WHEN** a tag is created twice
- **THEN** it stays one tag

#### Scenario: The at sign
- **WHEN** a tag is created as " @home "
- **THEN** its name is home

#### Scenario: A blank name
- **WHEN** a tag is created with a blank name or an at sign alone
- **THEN** it is refused

#### Scenario: A name the context has
- **WHEN** a tag is created with a name the context has, in another case
- **THEN** it is refused

### Requirement: Tagging a task
Tagging an open task SHALL write one event and the task SHALL list the tag and the tag the task, tagging twice being the
same as once and tagging with a tag the task has writing nothing. Untagging SHALL take the tag off and leave the others,
and write nothing for a tag the task does not have. A task that is not open, a tag that does not exist and a tag of
another context SHALL be refused. A task SHALL have its tags in the order they were created.

#### Scenario: Tagged
- **WHEN** a task is tagged
- **THEN** it lists the tag, and the tag lists the task

#### Scenario: Tagged twice
- **WHEN** a task is tagged twice with the same tag
- **THEN** it is the same as once

#### Scenario: Untagged
- **WHEN** a tag is taken off a task
- **THEN** the task loses it and keeps its other tags

#### Scenario: Another context's tag
- **WHEN** a task is tagged with a tag of another context
- **THEN** it is refused

#### Scenario: Not open
- **WHEN** a task that is not open is tagged
- **THEN** it is refused

### Requirement: Tagging by name
Tagging by name SHALL use the tag the context has under that name, ignoring case and the at sign, or create the tag in
the task's context. Setting a task's tags from a list SHALL add the tags it lacks, creating those the context lacks,
take off those the list lacks, write nothing for the same tags in any case and order and with at signs, and take every
tag off for an empty list. Tag names read from text SHALL be comma-separated, without blanks, at signs or repeats.

#### Scenario: An existing name
- **WHEN** a task is tagged by a name the context has
- **THEN** it gets that tag

#### Scenario: A new name
- **WHEN** a task is tagged by a new name
- **THEN** the tag is created in the task's context and put on the task

#### Scenario: A list of tags
- **WHEN** a task's tags are set from a list
- **THEN** the tags it lacks are added, and the ones the list lacks are taken off

#### Scenario: The same tags
- **WHEN** the same tags are set in another case and order
- **THEN** nothing is written

#### Scenario: Names from text
- **WHEN** tag names are read from "home, @work,, home"
- **THEN** they are home and work

### Requirement: Tags and the life of a task
Tags SHALL survive completing a task and reopening it, and a completed task SHALL not be listed under its tag or counted.
Taking a task to another context SHALL take its tags off, and taking a project there SHALL take the tags off its tasks.
A context SHALL count the open tasks of each of its tags, zero for a tag no open task carries.

#### Scenario: Completed and reopened
- **WHEN** a tagged task is completed and reopened
- **THEN** it has its tags again

#### Scenario: Completed tasks are not listed
- **WHEN** a tagged task is completed
- **THEN** it leaves its tag's list and the count

#### Scenario: To another context
- **WHEN** a tagged task is taken to another context
- **THEN** its tags are taken off, and the tag stays behind

#### Scenario: Counts
- **WHEN** a context's tags are counted
- **THEN** each has the number of open tasks that carry it, zero for none

### Requirement: Deleting a tag
Deleting a tag SHALL write one event and take it off the context and off every task that carried it, leaving the tasks.
A tag that does not exist SHALL be refused. The number of tasks that use a tag SHALL be known before it is deleted, a
filter or a pick on the tag SHALL be dropped with it, and deleting it SHALL be undone by making the tag again and putting
it back on the open tasks that carried it, unless a completed task carries it.

#### Scenario: Deleted
- **WHEN** a tag is deleted
- **THEN** it leaves the context and every task that carried it, and the tasks stay

#### Scenario: Gone after a relaunch
- **WHEN** a tag is deleted and the app is relaunched
- **THEN** it is gone from the view and from the tasks

#### Scenario: Undone
- **WHEN** a tag's deletion is undone
- **THEN** the tag is made again and put back on the open tasks that carried it

#### Scenario: Final
- **WHEN** a completed task carries the tag
- **THEN** deleting it cannot be taken back

### Requirement: The Tags view
The Tags view SHALL list the tags of the context with how many open tasks each has, list no task until a tag is picked and
then the tasks that carry it, and pick no task itself. Another context SHALL have its own tags, and the tag picked in the
first SHALL be dropped. A tag SHALL stay picked when the view comes back, and taking a tag off a card SHALL take the
task off the list.

#### Scenario: The tags and their counts
- **WHEN** the Tags view is opened
- **THEN** the tags of the context are listed with their counts

#### Scenario: A tag is picked
- **WHEN** a tag is picked
- **THEN** the tasks that carry it are listed, and a relaunch still has them

#### Scenario: Another context
- **WHEN** the context is switched
- **THEN** the tags of the other context are listed, and the pick is dropped

#### Scenario: Taken off a card
- **WHEN** a tag is taken off a task's card
- **THEN** the task leaves the tag's list
