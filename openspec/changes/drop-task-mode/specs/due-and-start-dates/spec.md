# Spec Delta

## REMOVED Requirements

### Requirement: A start date
**Reason**: A start date only hid a task from the candidates until a day, and a task can be planned for that day instead.
It adds a second kind of date for the user to keep in mind.
**Migration**: None. `TaskDeferUntilSet` stays a known event and replays as ignored, so every old log replays. A task that
was held back becomes a candidate.

## ADDED Requirements

### Requirement: The due date is called Deadline
The due date of a task SHALL be called Deadline wherever the app shows it: its card, the filter, the calendar and the
menus. It SHALL say when something must be done by someone else, while the entries are the user's own plan.

#### Scenario: The card
- **WHEN** a task's card is shown
- **THEN** the field for its due date is called Deadline, and there is no Start field
