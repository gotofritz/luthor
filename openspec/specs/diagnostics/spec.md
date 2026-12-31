# diagnostics Specification

## Purpose

Failures and, in Developer mode, what the app does are written to a diagnostics log on this Mac only, never with the text of
a task. This spec holds the diagnostics log, Developer mode and finding a task by its ID. The user-facing description is in
`docs/user-guide.md`, "Backups, privacy and the diagnostics log" and "Developer mode".

## Requirements

### Requirement: The diagnostics log
A message SHALL be written as a line that starts with the time, messages following each other, and a message of several lines
SHALL stay one line. The file and its folder SHALL be private, and the configuration SHALL put it next to the default log
whatever the log's place. A file past its limit SHALL be set aside as `.1`, replacing the older one, and a new one start. A
folder that cannot be written SHALL not stop the app: nothing is recorded.

#### Scenario: A message is a line
- **WHEN** a message is written
- **THEN** it is a line that starts with the time

#### Scenario: Messages follow
- **WHEN** several messages are written
- **THEN** they follow each other, and a message of several lines stays one line

#### Scenario: Private
- **WHEN** the file is made
- **THEN** it and its folder are private

#### Scenario: Rotating
- **WHEN** the file is past its limit
- **THEN** it is set aside as `.1`, replacing the older one, and a new one starts

#### Scenario: A failure to record
- **WHEN** the folder cannot be written
- **THEN** the app goes on and nothing is recorded

#### Scenario: Its place
- **WHEN** the configuration places it
- **THEN** it is next to the default log, whatever the log's place

### Requirement: Compactions in the diagnostics log
A failed compaction SHALL be recorded, and one that worked SHALL be recorded with the backup folder. While Developer mode is on
a compaction that worked SHALL write its steps, and otherwise only the result.

#### Scenario: A failed compaction
- **WHEN** a compaction fails
- **THEN** it is recorded

#### Scenario: A compaction that worked
- **WHEN** a compaction works
- **THEN** it is recorded with the backup folder

#### Scenario: Step by step
- **WHEN** Developer mode is on
- **THEN** a compaction that worked writes its steps, and only the result otherwise

### Requirement: Developer mode
Developer mode SHALL start off, stay on for 24 hours and then switch itself off, be turned off by hand, and start the 24 hours
again when turned on again. It SHALL be kept as plain data, for the app to put in its defaults, and never in the log.

#### Scenario: It starts off
- **WHEN** nothing has been set
- **THEN** it is off

#### Scenario: It switches itself off
- **WHEN** it is turned on
- **THEN** it stays on for 24 hours and then switches itself off

#### Scenario: Turned off
- **WHEN** it is turned off
- **THEN** it is off

#### Scenario: Turned on again
- **WHEN** it is turned on again
- **THEN** the 24 hours start again

#### Scenario: Kept as data
- **WHEN** it is kept
- **THEN** it is plain data for the app to put in its defaults

### Requirement: Debug lines
A debug line SHALL not be written while Developer mode is off, its text not even built, and while it is on SHALL be written
as a line marked `debug`. While it is on the file MAY grow to the larger limit before it is set aside. What the user does
SHALL be written as debug lines with IDs and never the text of a task, a command that writes nothing SHALL leave no line, and
a reload that finds something another Mac wrote SHALL say how long it took. With Developer mode off nothing SHALL be written
about what the user does.

#### Scenario: Off
- **WHEN** Developer mode is off
- **THEN** a debug line is not written, and its text is not even built

#### Scenario: Marked
- **WHEN** Developer mode is on
- **THEN** a debug line is written as a line marked debug

#### Scenario: A larger limit
- **WHEN** Developer mode is on
- **THEN** the file may grow to the larger limit before it is set aside

#### Scenario: IDs, not text
- **WHEN** the user acts in Developer mode
- **THEN** debug lines carry IDs and never the text of a task

#### Scenario: Nothing written, nothing logged
- **WHEN** a command writes nothing
- **THEN** it leaves no line

#### Scenario: Reloads are timed
- **WHEN** a reload finds something another Mac wrote
- **THEN** it says how long it took

#### Scenario: Nothing while off
- **WHEN** Developer mode is off
- **THEN** nothing is written about what the user does

### Requirement: Finding a task by ID
An ID from the log, as written or as its first eight characters, SHALL take the user to the task in any context. An ID that
matches nothing, or too many items, SHALL say so and move nothing, and searching `id:` and the start of an ID SHALL narrow the
lists to that task.

#### Scenario: A known ID
- **WHEN** an ID or its first eight characters is looked up
- **THEN** it takes the user to the task, in any context

#### Scenario: An unknown ID
- **WHEN** an ID matches nothing or too many items
- **THEN** it says so and moves nothing

#### Scenario: Searching by ID
- **WHEN** `id:` and the start of an ID is searched
- **THEN** the lists narrow to that task
