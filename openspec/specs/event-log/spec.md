# event-log Specification

## Purpose

The event log is the source of truth: an append-only file of events from which every screen is replayed. This spec
holds what must stay true however the format and the code grow, so old logs keep their meaning, several devices
converge, and damage to a line never costs the user their data. The fields of each event are in
`docs/event-reference.md`; the files and line format are in `docs/log-format.md`.

## Requirements

### Requirement: Appending never changes what was written
The log SHALL only ever grow: appending an event SHALL leave every byte already in the file as it was, and events
SHALL read back in the order they were appended. When the last line lacks its newline (a torn write), the next
append SHALL start on a fresh line, and appending to a file that ends in a newline SHALL add no blank line.

#### Scenario: Earlier bytes are untouched
- **WHEN** an event is appended to a log that already holds events
- **THEN** the file starts with exactly the bytes it held before

#### Scenario: Events read back in order
- **WHEN** events are appended one after another
- **THEN** reading the log returns them in the order they were appended

#### Scenario: A torn last line
- **WHEN** the last line of the file has no final newline and an event is appended
- **THEN** the new event starts on a fresh line

### Requirement: Replay is deterministic
Replaying the same set of events SHALL give the same state whatever order they arrive in, and an event that appears
twice (the same ID) SHALL apply once. Reducers SHALL NOT read a clock, make an ID or use randomness.

#### Scenario: Any arrival order
- **WHEN** the same events are replayed in reverse order
- **THEN** the state is the same

#### Scenario: Duplicates
- **WHEN** the same events are replayed twice over
- **THEN** the state is the same as after one replay

### Requirement: Old logs always replay
The event format SHALL be frozen: a field is never renamed and never changes its meaning, and a change is a new
event type or a new optional field. A checked-in golden log with a line for every event type SHALL replay to the
library its checked-in state describes, so what an old log means is guarded as well as that it decodes.

#### Scenario: The golden log keeps its meaning
- **WHEN** the golden log is replayed
- **THEN** it gives the library in `golden-state.yaml`

#### Scenario: Every event type is guarded
- **WHEN** an event type exists
- **THEN** the golden log holds a line for it

### Requirement: A newer build's events are skipped, not lost
An event of a type this build does not know, or a known event with an enum value it does not know, SHALL be skipped
on read without being reported as damage, and its line SHALL stay in the file, so an older build can open a newer
log.

#### Scenario: An unknown type
- **WHEN** the log holds a line of an event type this build does not know, between two known events
- **THEN** reading returns the two known events and no error

#### Scenario: The line stays
- **WHEN** events are appended to a log holding a line of an unknown type
- **THEN** that line is still in the file, first

#### Scenario: An unknown enum value
- **WHEN** a known event holds a value of a closed list this build does not know
- **THEN** it is skipped like an unknown type, not reported as damaged

### Requirement: A damaged line is reported, not fatal
A line that is not a valid event SHALL be reported with its file and line number and left out of the state, and the
rest of the log SHALL still be read. Repair Log SHALL move this device's bad lines into `<file>.rejected` and keep
every event, SHALL change nothing in a clean log, and SHALL never touch another device's file.

#### Scenario: A bad line in the middle
- **WHEN** a line in the middle of the log is damaged
- **THEN** it is reported with its line number and every other event is read

#### Scenario: Repair moves bad lines aside
- **WHEN** Repair Log runs on a log with bad lines
- **THEN** the bad lines move to the `.rejected` file and every event stays in the log

#### Scenario: Another device's bad line
- **WHEN** a bad line is in another device's file in the shared folder
- **THEN** it is reported with its file name and left where it is
