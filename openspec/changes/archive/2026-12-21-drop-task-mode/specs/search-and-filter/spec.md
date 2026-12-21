# Spec Delta

## REMOVED Requirements

### Requirement: What a filter keeps
**Reason**: There is no mode to filter by, so the scenario about a mode goes, and the requirement is stated again without it.
**Migration**: See "What a filter keeps open tasks".

## ADDED Requirements

### Requirement: What a filter keeps open tasks
With no filter every open task of the context SHALL be kept and nothing of another context. A tag SHALL keep the tasks
that carry it and several tags the tasks that carry any of them, a priority the tasks that have it and several the tasks
that have any of them, no priority being one. A text SHALL keep the tasks whose title or notes contain it, whatever the
case, and a text of only spaces SHALL keep every task and not count as a filter. A project SHALL keep its tasks and those
of its sub-projects, a planned day the tasks planned for it. Nothing completed SHALL be kept.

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
