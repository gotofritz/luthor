# Spec Delta

## REMOVED Requirements

### Requirement: Applying an edit
**Reason**: There is no mode to set, so the two scenarios about a mode go with it, and the requirement is stated again
without them.
**Migration**: See "Applying an edit to every selected task".

## ADDED Requirements

### Requirement: Applying an edit to every selected task
Setting a field SHALL apply it to every selected task as one step to undo. The project, due date, tags, scheduled day,
repeat and a note SHALL be applied this way. Removing a tag SHALL take it off the tasks that carry it, and a repeat set on
tasks with no due date SHALL count from when they are done.

#### Scenario: Every field at once
- **WHEN** a project, a due date and tags are set
- **THEN** they are applied to every task, and Undo is one step

#### Scenario: Removing a tag
- **WHEN** a tag is removed
- **THEN** it comes off the tasks that carry it

#### Scenario: A repeat with no due date
- **WHEN** a repeat is set on tasks with no due date
- **THEN** it counts from when they are done

## MODIFIED Requirements

### Requirement: What the card shows
A value SHALL show only where all the selected tasks agree, and the tags all of them carry SHALL be apart from the ones
only some carry.

#### Scenario: Agreement
- **WHEN** the selected tasks have different priorities
- **THEN** the priority shows no value, and shows one where they all agree

#### Scenario: Common tags
- **WHEN** some tags are carried by all and some by a few
- **THEN** the card shows them apart
