# Spec Delta

## ADDED Requirements

### Requirement: The block made for an entry is shown
When a block is made for an entry by clicking its date, or by choosing a day from its calendar icon, the day of the block
SHALL become the day the plan shows and the hour grid SHALL scroll so that the middle of the block is at the middle of the
grid. When nothing is made, the day shown and the scroll SHALL stay as they were.

#### Scenario: The block is centred
- **WHEN** the date of an entry is clicked and a block is made for it on the day shown
- **THEN** the grid is asked to put the middle of that block at its middle

#### Scenario: Another day
- **WHEN** the date of an entry is clicked while the plan shows another day than the entry's
- **THEN** the plan shows the entry's day and the grid is asked to centre the block

#### Scenario: Nothing made
- **WHEN** the date of an entry is clicked on a day with no room for a block
- **THEN** the day shown stays and the grid is not asked to scroll
