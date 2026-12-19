# Spec Delta

## MODIFIED Requirements

### Requirement: Applying an edit
Setting a field SHALL apply it to every selected task as one step to undo. The project, due date, tags, scheduled day,
repeat, mode and a note SHALL be applied this way. Removing a tag SHALL take it off the tasks that carry it, standalone mode SHALL stop the repeat of the tasks it is set on, and a repeat set on tasks with no due date SHALL count from
when they are done.

#### Scenario: Every field at once
- **WHEN** a project, a due date and tags are set
- **THEN** they are applied to every task, and Undo is one step

#### Scenario: A mode
- **WHEN** a mode is set
- **THEN** every task has it, in one step to undo

#### Scenario: A mode stops a repeat
- **WHEN** standalone mode is set on repeating tasks
- **THEN** their repeat stops

#### Scenario: Removing a tag
- **WHEN** a tag is removed
- **THEN** it comes off the tasks that carry it

#### Scenario: A repeat with no due date
- **WHEN** a repeat is set on tasks with no due date
- **THEN** it counts from when they are done
