# Spec Delta

## ADDED Requirements

### Requirement: Task Done on the card
The card of an open task SHALL offer a Task Done button, which does what ticking the task in a list does: it completes the
task, and for a task with a repeat rule it finishes the occurrence and leaves the task open, the button then being called Done
This Time. The card of a completed or dropped task SHALL not offer it. The card of a task SHALL not have an Add Tasks button;
Add Tasks stays in the context menu of a task and in a project's column.

#### Scenario: Done from the card
- **WHEN** Task Done is chosen on the card of an open task with no repeat rule
- **THEN** the task is completed on that day

#### Scenario: A repeating task
- **WHEN** the card of a task with a repeat rule is shown, and its button is chosen
- **THEN** the button is called Done This Time, the occurrence is finished and the task stays open

#### Scenario: A completed task
- **WHEN** the card of a completed task is shown
- **THEN** it offers no Task Done button
