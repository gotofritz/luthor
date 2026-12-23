## MODIFIED Requirements

### Requirement: Entries
An entry SHALL have its own ID, text and optionally a tick, a day, a start time and minutes, and entries SHALL come in
the order they were written, a new one at its position or last. Adding an entry SHALL write one event with its text
trimmed, changing one SHALL replace all of it and write nothing when nothing changes, and removing one SHALL take the blocks
that are for it off too, ticked or not, writing a removal for each block and then one for the entry, as one step to undo. A blank text, negative minutes, a start time below zero, a task that is not open and an entry that is not there
SHALL be refused or set aside. Entries written by two devices at once SHALL all stay, in the same order whatever order
they arrive in.

#### Scenario: Added
- **WHEN** an entry is added with text around by spaces
- **THEN** one event is written with the text trimmed

#### Scenario: Changed
- **WHEN** an entry is changed
- **THEN** all of it is replaced and its place is kept

#### Scenario: Refused
- **WHEN** an entry has blank text or negative minutes
- **THEN** it is refused

#### Scenario: Removed
- **WHEN** an entry with no block is removed
- **THEN** one event is written, and one that is not there is set aside

#### Scenario: Removed with its blocks
- **WHEN** an entry that has a block is removed, the block ticked or not
- **THEN** the block is removed with it and the task's other entries and blocks stay

#### Scenario: Removal undone
- **WHEN** the removal of an entry that had a block is undone
- **THEN** the entry is back in its place and so is its block

#### Scenario: Two devices at once
- **WHEN** two devices add entries to the same task at the same time
- **THEN** all of them stay, in the same order on both

#### Scenario: A completed task
- **WHEN** a task is completed
- **THEN** it keeps its entries and takes no new ones

#### Scenario: Deleted
- **WHEN** a task is deleted
- **THEN** its entries go with it

#### Scenario: Duplicated
- **WHEN** a task is duplicated
- **THEN** the copy has the mode and entries with IDs of their own

#### Scenario: Undo
- **WHEN** adding, changing and removing an entry are undone
- **THEN** each is taken back, and a removed entry comes back in its place
