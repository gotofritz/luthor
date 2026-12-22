# Spec Delta

## MODIFIED Requirements

### Requirement: Applying an edit to every selected task
Setting a field SHALL apply it to every selected task as one step to undo. The project, due date, tags, scheduled day,
repeat and a note SHALL be applied this way. Removing a tag SHALL take it off the tasks that carry it, and a repeat SHALL be
set as it is given, whether or not the tasks have a Deadline.

#### Scenario: Every field at once
- **WHEN** a project, a due date and tags are set
- **THEN** they are applied to every task, and Undo is one step

#### Scenario: Removing a tag
- **WHEN** a tag is removed
- **THEN** it comes off the tasks that carry it

#### Scenario: A repeat with no due date
- **WHEN** a repeat is set on tasks with no due date
- **THEN** every task has the rule as given and still has no due date
