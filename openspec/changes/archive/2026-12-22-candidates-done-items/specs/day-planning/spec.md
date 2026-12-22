# Spec Delta

## ADDED Requirements

### Requirement: Done items in the candidates list
The candidates list of a day SHALL end with a Done section holding the tasks completed on that day (or standing on its grid as done) and the open tasks that
have a ticked block on it, one row for each task, dimmed with the title struck through, below the candidates and the leftovers.
A row of it SHALL be selected, show its card and be ticked back open like any row. The header of the list SHALL offer a Show done
items choice, on to begin with and kept for the device, which hides the section when off. The section SHALL be empty, and have no
heading, when nothing was done on the day.

#### Scenario: Completed that day
- **WHEN** a task was completed on the day shown
- **THEN** it is in the Done section, dimmed

#### Scenario: A ticked block
- **WHEN** an open task has a ticked block on the day shown
- **THEN** it is in the Done section, dimmed, as well as wherever its open work is

#### Scenario: Another day
- **WHEN** another day is shown
- **THEN** the Done section holds what was done on that day

#### Scenario: Hidden
- **WHEN** Show done items is off
- **THEN** the Done section is not listed, and turning it on lists it again

#### Scenario: Kept
- **WHEN** Show done items is turned off and the app is launched again
- **THEN** it is still off

#### Scenario: Nothing done
- **WHEN** nothing was done on the day shown
- **THEN** there is no Done section

### Requirement: The selected row is in view
When a task is selected from outside the candidates list, by clicking its block on the hour grid or a done block, its row, in
whichever section, SHALL be scrolled into view and highlighted. A selection made in the list itself SHALL not scroll it.

#### Scenario: From the grid
- **WHEN** a block is clicked on the grid and its task has a row in the list
- **THEN** the row is selected and asked to be scrolled into view

#### Scenario: From the list
- **WHEN** a row is clicked in the list
- **THEN** the list is not asked to scroll
