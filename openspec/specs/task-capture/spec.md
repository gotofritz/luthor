# task-capture Specification

## Purpose

Capturing a task must be as fast as typing a line and pressing Return. This spec holds what the capture field does
with what is typed, including the quick-capture syntax (`!a`, `!b`, `!c`, `!someday` and `<n>m`). The user-facing
description is in `docs/user-guide.md`, "Capturing a task".

## Requirements

### Requirement: A title is needed
Capturing SHALL trim the whitespace around the title and SHALL refuse a title that is blank, whether it was empty
or held only quick-capture tags.

#### Scenario: Surrounding whitespace is trimmed
- **WHEN** the user captures "  buy milk " followed by a newline
- **THEN** the task's title is "buy milk"

#### Scenario: A blank title is refused
- **WHEN** the user captures an empty line or only whitespace
- **THEN** nothing is written and the capture is refused as a blank title

#### Scenario: Only tags is a blank title
- **WHEN** the user captures "!a 15m"
- **THEN** nothing is written and the capture is refused as a blank title

### Requirement: Priority tags
`!a`, `!b` and `!c` anywhere in the captured text SHALL set the priority Critical, Important and Optional, and
`!someday` SHALL set the someday priority. A tag SHALL be read in any case, SHALL be taken out of the title, and
when a tag is repeated the last one SHALL win. An unknown `!` word SHALL stay in the title.

#### Scenario: A, B and C
- **WHEN** the user captures "call bank !a", "call bank !b" and "call bank !c"
- **THEN** the tasks are Critical, Important and Optional, each titled "call bank"

#### Scenario: Case does not matter
- **WHEN** the user captures "call bank !A"
- **THEN** the task is Critical and titled "call bank"

#### Scenario: Someday
- **WHEN** the user captures "call bank !someday"
- **THEN** the task has the someday priority and is titled "call bank"

#### Scenario: A tag in the middle
- **WHEN** the user captures "call !a the bank"
- **THEN** the task is Critical and titled "call the bank"

#### Scenario: The last tag wins
- **WHEN** the user captures "call bank !a !c"
- **THEN** the task is Optional

#### Scenario: An unknown tag stays
- **WHEN** the user captures "call bank !x"
- **THEN** the title is "call bank !x" and the task has no priority

### Requirement: Estimate tag
`<n>m` anywhere in the captured text, with n above zero, SHALL set the estimate in minutes and be taken out of the
title. Zero or negative minutes SHALL stay in the title.

#### Scenario: An estimate
- **WHEN** the user captures "call bank 15m"
- **THEN** the task is titled "call bank" and estimated at 15 minutes

#### Scenario: Priority and estimate in any order
- **WHEN** the user captures "15m call bank !a"
- **THEN** the task is titled "call bank", Critical and estimated at 15 minutes

#### Scenario: Not a positive number of minutes
- **WHEN** the user captures "call bank 0m" or "call bank -5m"
- **THEN** the text stays in the title and the task has no estimate

### Requirement: Tags are events of their own
Capturing SHALL write a `TaskCaptured` event, and one `TaskPrioritized` and one `TaskEstimated` only for the tags
the text held, so the format of a capture does not change when the syntax grows. Capturing into a project SHALL read
the same syntax.

#### Scenario: Plain text writes one event
- **WHEN** the user captures "buy milk"
- **THEN** one `TaskCaptured` event is written

#### Scenario: Each tag writes its own event
- **WHEN** the user captures "call bank !a 15m"
- **THEN** a `TaskCaptured`, a `TaskPrioritized` and a `TaskEstimated` event are written, in that order

#### Scenario: Captured into a project
- **WHEN** the user captures "call bank !b" into a project
- **THEN** the task is filed in that project and is Important
