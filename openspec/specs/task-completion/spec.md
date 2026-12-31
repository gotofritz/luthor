# task-completion Specification

## Purpose

What it means for a task or project to be completed, dropped and reopened. A task that repeats is completed in its
own way, which is in the `repeating-tasks` spec. The user-facing description is in `docs/user-guide.md`, "Completing a
task"; the events are `TaskCompleted`, `TaskDropped` and `TaskReopened` in `docs/event-reference.md`.

## Requirements

### Requirement: A completed task leaves the open ones
Completing an open task SHALL keep it as completed, apart from the open tasks, in the context it was in and with the
priority and estimate it had, and the completed tasks SHALL be listed in the order they were completed. Completing
a task again SHALL change nothing. Dropping a task SHALL keep it as dropped, not as completed.

#### Scenario: Kept as completed
- **WHEN** an open task is completed
- **THEN** it is in the completed tasks and no longer in the open ones

#### Scenario: Completed in order
- **WHEN** several tasks are completed one after another
- **THEN** the completed tasks are listed in the order they were completed

#### Scenario: In its own context, with its details
- **WHEN** a task with a priority and an estimate is completed in a context
- **THEN** the completed task is in that context and keeps its priority and estimate

#### Scenario: Completed twice
- **WHEN** a completed task is completed again
- **THEN** there is still one completed copy

#### Scenario: Dropped is not completed
- **WHEN** a task is dropped
- **THEN** it is kept as dropped and is not among the completed tasks

### Requirement: Completed items can be shown again
Completed and dropped items SHALL leave the lists, and the Completed Tasks choice of a view SHALL bring them back,
dimmed, after the open ones. The choice SHALL be kept per view across a relaunch.

#### Scenario: Hidden, shown again, and kept
- **WHEN** a task and a project are completed, then shown with the completed choice, then the app is relaunched
- **THEN** they disappear, show again, and are still completed after the relaunch

### Requirement: Reopening a task
Reopening a completed or dropped task SHALL make it open again. It SHALL go back into its project while that
project is open, and be loose (in the Inbox) otherwise, and it SHALL take its place by capture order, not at the
end. A task that is not completed SHALL be left as it is.

#### Scenario: Open again in the Inbox
- **WHEN** a completed task with no project is reopened
- **THEN** it is open and in the Inbox

#### Scenario: Back into its project
- **WHEN** a completed task whose project is still open is reopened
- **THEN** it is open again in that project

#### Scenario: Its project was completed
- **WHEN** a completed task whose project has been completed is reopened
- **THEN** it comes back loose

#### Scenario: A dropped task
- **WHEN** a dropped task is reopened
- **THEN** it is open again

#### Scenario: Reopening what is open
- **WHEN** a task that is not completed is reopened
- **THEN** nothing changes

### Requirement: Completing a project takes what is in it
Completing a project SHALL complete the open tasks and sub-projects filed in it, at any depth, and remember where a
sub-project was nested. Only the project that was completed itself SHALL be reopenable: what it took along SHALL
not be reopened by itself.

#### Scenario: Open tasks go with it
- **WHEN** a project holding open tasks is completed
- **THEN** its tasks are completed with it

#### Scenario: Only the root can be reopened
- **WHEN** a task that was completed along with its project is reopened by itself
- **THEN** nothing changes and the project must be reopened

#### Scenario: Reopening brings the cascade back
- **WHEN** a completed project is reopened
- **THEN** it comes back with the tasks and sub-projects completed along with it

#### Scenario: A task completed on its own stays completed
- **WHEN** a project is reopened that held a task completed on its own before the project was
- **THEN** that task stays completed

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
