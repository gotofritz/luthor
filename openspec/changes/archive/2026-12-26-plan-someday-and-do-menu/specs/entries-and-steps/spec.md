# Spec Delta

## MODIFIED Requirements

### Requirement: Scheduling from an entry
An entry that is not ticked and has no block SHALL show its date as a control, and a calendar icon beside it, or in its
place when it has no date. Clicking the date SHALL plan the task for that day and put a block for that entry on it, in the
first gap (from now on today, else from the start of the day) and as long as the task's estimate, also when the task is
planned for the day already. Choosing a day from the calendar icon SHALL do the same, giving the entry that day; its popover SHALL offer Today and Tomorrow as buttons above the day picker, so that today can be chosen while the picker already shows it. The block
SHALL be for that entry, whichever entries come before it, and the choice SHALL be one step to undo. A day with no room
SHALL leave everything as it was. A ticked entry that has no block SHALL show its date as text only, and the date of an entry that has a block SHALL show that block instead (see "Showing the block of an entry").

#### Scenario: Clicking a date
- **WHEN** the date of an unticked entry that has no block is clicked on a task planned for another day
- **THEN** the task is planned for the entry's date, with its open blocks taken along, and the entry has a block there

#### Scenario: Already planned that day
- **WHEN** the date of an unticked entry that has no block is clicked on a task already planned for that day
- **THEN** a block for that entry is put on the day, and the task's other blocks stay

#### Scenario: A chosen entry
- **WHEN** two entries dated today are not ticked and have no block, and the date of the second is clicked
- **THEN** the new block is for the second entry, and the first is left as it was

#### Scenario: Changing a date
- **WHEN** a day is chosen from the calendar icon of an unticked entry that has no block and a date
- **THEN** the entry has the chosen day, the task is planned for it and the entry has a block there

#### Scenario: An entry with no date
- **WHEN** a day is chosen from the calendar icon of an entry with no date
- **THEN** the entry has that date and a block, and the task is planned for it, in one step to undo

#### Scenario: Today from the icon
- **WHEN** Today is pressed in the popover of the calendar icon of an unticked entry that has no block and no date
- **THEN** the entry has today's date and a block there, as when today is picked from the day picker

#### Scenario: Tomorrow from the icon
- **WHEN** Tomorrow is pressed in the popover of the calendar icon of an unticked entry that has no block
- **THEN** the entry has tomorrow's date and a block there

#### Scenario: No room
- **WHEN** the date of an entry is clicked on a day with no room left for a block
- **THEN** nothing is written and the window says there is no room

#### Scenario: A someday task
- **WHEN** the date of an entry of a someday task is clicked
- **THEN** the task is promoted to no priority, planned for the day and the entry has a block there, in one step to undo

#### Scenario: History is text
- **WHEN** the entry is ticked and has no block
- **THEN** its date is shown as text and cannot be clicked
