## REMOVED Requirements

### Requirement: Converting to multiple keeps the task as its first entry
**Reason**: Nothing in the app converts a completed task by changing its mode; the done case is now Add Another Block on
a completed standalone task, which makes what was done the first entry (see `day-calendar`).
**Migration**: None; the entry is made by that action.

## ADDED Requirements

### Requirement: Converting an open task to multiple adds no entry
Converting an open standalone task to multiple mode SHALL add no entry to its History. Changing the mode of a task
that is not open SHALL be refused: a completed standalone task is converted by Add Another Block (see `day-calendar`),
which makes what was done its first entry.

#### Scenario: An open standalone task adds no entry
- **WHEN** an open standalone task is converted to multiple
- **THEN** its History is empty

#### Scenario: A completed task keeps its mode
- **WHEN** the mode of a completed standalone task is set to multiple
- **THEN** the change is refused and the task stays standalone
