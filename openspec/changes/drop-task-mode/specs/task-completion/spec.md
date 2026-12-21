# Spec Delta

## ADDED Requirements

### Requirement: Ticking a task
Ticking an open task, wherever its tick is shown (a row, a list, its card, or a planned task on the Hour grid that has no
block), SHALL complete it on the day it is ticked and drop its entries not ticked, the same for every task. For a task with
a repeat rule it SHALL finish this occurrence instead and leave the task open (see `repeating-tasks`). The tick SHALL
be one round shape, and say Complete, or Done this time for a task with a repeat rule.

#### Scenario: A task is ticked
- **WHEN** an open task is ticked
- **THEN** it is completed on that day

#### Scenario: A task with entries is ticked
- **WHEN** an open task with a ticked entry and an unticked one is ticked
- **THEN** it is completed, the unticked entry is dropped and the ticked one stays in its entries

#### Scenario: A repeating task is ticked
- **WHEN** a task with a repeat rule is ticked
- **THEN** its occurrence is finished and the task stays open

#### Scenario: The tooltip
- **WHEN** the tick of a task with a repeat rule is shown
- **THEN** it says Done this time, and any other task's says Complete

### Requirement: A tick on a block logs a sitting
A tick on a block SHALL log the sitting, not complete the task: it ticks the block and its entry (see `entries-and-steps`)
and leaves the task open, for every task. It SHALL be a square box that ticks and unticks, and the block's menu SHALL offer
Finished, which ticks it and also completes the task.

#### Scenario: A task with one block
- **WHEN** the block of a task with no repeat rule is ticked
- **THEN** the block and its entry are ticked and the task is still open

#### Scenario: Finished from the menu
- **WHEN** Finished is chosen in the menu of a block
- **THEN** the block is ticked and the task is completed
