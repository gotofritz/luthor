## ADDED Requirements

### Requirement: An entry with no tick is information
An entry that has no tick box (neither ticked nor unticked) SHALL be plain information: a new block of the task and
Split into steps SHALL NOT take it as the entry they are for, and it SHALL NOT count as an occurrence or give the task a
date.

#### Scenario: A block passes an entry with no tick
- **WHEN** a block is added to a task in multiple mode whose only entry has no tick box
- **THEN** the block makes an entry of its own and the first one is left as it was
