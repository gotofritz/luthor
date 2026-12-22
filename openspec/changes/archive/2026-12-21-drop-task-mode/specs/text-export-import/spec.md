# Spec Delta

## REMOVED Requirements

### Requirement: What an export carries
**Reason**: A task has no mode and no start date, so an export carries neither, and the scenario about a start date goes.
**Migration**: See "What an export holds". A file with a `mode` or a start date still imports, and both are read and ignored.

## ADDED Requirements

### Requirement: What an export holds
An export SHALL name its format version and carry contexts, tags, tasks and projects: for each item its title, notes,
priority, estimate, kind, parent, the day created, whether it is open, completed or dropped, and its planned day, due date
with its time of day, repeat, delegation and tags, with a task's entries. Settings and the weekly
project review SHALL be carried. An item finished on its own SHALL stay so and one a project took along SHALL be listed with
that project. A project turned back into a task SHALL stay a task, a renamed default context SHALL keep its name, and a
finished task left behind in another context SHALL be exported without that parent.

#### Scenario: The format is named
- **WHEN** the library is exported
- **THEN** the text names its format version

#### Scenario: Fields are carried
- **WHEN** an item has a priority, estimate, kind or day created
- **THEN** they are carried

#### Scenario: A due time
- **WHEN** a due date has a time of day
- **THEN** it is carried, so compacting the log does not lose it

#### Scenario: Settings and reviews
- **WHEN** the library has settings and a weekly project review
- **THEN** they are carried

#### Scenario: Finished items
- **WHEN** an item was finished on its own, or a project took it along
- **THEN** the first stays so and the second is listed with that project

#### Scenario: A demoted project
- **WHEN** a project is turned back into a task once its tasks were done
- **THEN** it is still a task after a round trip

#### Scenario: A renamed default context
- **WHEN** the default context is renamed
- **THEN** it keeps its name

#### Scenario: A task left behind
- **WHEN** a task finished in a context its project later left is exported
- **THEN** it is exported without that parent

#### Scenario: An unknown context
- **WHEN** an item is in a context the export does not list
- **THEN** it is an error
