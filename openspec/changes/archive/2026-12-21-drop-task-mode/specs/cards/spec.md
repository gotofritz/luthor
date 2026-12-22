# Spec Delta

## ADDED Requirements

### Requirement: The estimate sits under the entries
On the card of an open task the estimate SHALL be shown directly below the Entries list, or below its heading when the list is
empty, and labelled to say that it is the length each block of the task starts with, not the length of the whole task. The
card of a project SHALL keep its estimate where it is, since a project's estimate is its own or the sum of its tasks'.

#### Scenario: Below the entries
- **WHEN** the card of an open task with entries is shown
- **THEN** the estimate is directly below the Entries list

#### Scenario: Below the heading
- **WHEN** the card of an open task with no entries is shown
- **THEN** the estimate is directly below the Entries heading

#### Scenario: What it says
- **WHEN** the estimate of a task is shown
- **THEN** its label says that it is the length of each block

#### Scenario: A project
- **WHEN** the card of a project is shown
- **THEN** its estimate is where it was, and says nothing about blocks
