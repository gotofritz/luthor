# log-segments Specification

## Purpose

A device's open file is sealed as a numbered segment when it reaches a size, so what Dropbox syncs is mostly files that never
change again. This spec holds how files are sealed, named and read. Compaction folds segments back into one file.

## Requirements

### Requirement: Sealing the open file
The next append past the size SHALL seal the file as segment 1 and write to a fresh one, and below the size nothing SHALL be
sealed. Segments SHALL be numbered in the order they were sealed, a file bigger than the size SHALL become one segment with
nothing cut, and a sealed segment SHALL keep its bytes while later events are appended. A sealed segment SHALL be as private as
the file it was, and SHALL hold only the events of its own device.

#### Scenario: A file is sealed
- **WHEN** an append is made past the size
- **THEN** the file is sealed as segment 1 and a fresh one written to

#### Scenario: Below the size
- **WHEN** the file is below the size
- **THEN** nothing is sealed

#### Scenario: Numbered in order
- **WHEN** segments are sealed
- **THEN** they are numbered in the order they were sealed

#### Scenario: A segment keeps its bytes
- **WHEN** later events are appended
- **THEN** a sealed segment keeps its bytes

#### Scenario: A big file
- **WHEN** a file is bigger than the size
- **THEN** it becomes one segment and nothing is cut

#### Scenario: A private segment
- **WHEN** a segment is sealed
- **THEN** it is as private as the file it was

#### Scenario: A foreign device
- **WHEN** a segment is given another device's events
- **THEN** it is refused

#### Scenario: Names never look like segments
- **WHEN** a device is named
- **THEN** the sign that marks a segment is not allowed in the name

#### Scenario: A sealed file in the window
- **WHEN** the open file is full
- **THEN** its old events are sealed into numbered segment files and new ones go to a fresh file

#### Scenario: A segment never changes
- **WHEN** more is captured after a segment is sealed
- **THEN** the segment never changes again

### Requirement: Reading across segments
Reading SHALL give every event across the segments and the open file, other devices' segments included. The half-synced last
line of another device's segment SHALL be skipped, but not of the device's own. After one or several rotations an incremental
read SHALL give each event once, in the files they are in, and an incremental read of the open file SHALL still work while no
rotation happens. An open file replaced by something else, not sealed, SHALL still send the reader back to the start.

#### Scenario: Across segments
- **WHEN** the log is read
- **THEN** every event is given across the segments and the open file

#### Scenario: Another device's segments
- **WHEN** another device has segments
- **THEN** they are read too

#### Scenario: A half-synced tail
- **WHEN** the last line of another device's segment is half synced
- **THEN** it is skipped, but not that of the device's own

#### Scenario: After a rotation
- **WHEN** a rotation has happened
- **THEN** an incremental read gives only what was appended, found in the segment the file became

#### Scenario: After several rotations
- **WHEN** several rotations have happened
- **THEN** an incremental read gives each event once, in the files they are in

#### Scenario: A replaced file
- **WHEN** the open file was replaced by something else, not sealed
- **THEN** the reader goes back to the start

#### Scenario: No rotation
- **WHEN** no rotation happens
- **THEN** an incremental read of the open file still works

#### Scenario: Other Mac reads segments
- **WHEN** another Mac reads the folder
- **THEN** it sees every task, those in segments and those in the open file

#### Scenario: Reopening
- **WHEN** the app is opened again
- **THEN** the Mac that wrote the tasks has every one

### Requirement: Repairing and compacting segments
Repair Log SHALL also move a damaged line out of this device's sealed segment, and Compact Log SHALL fold the segments into
one file and set the old ones aside.

#### Scenario: Repair reaches segments
- **WHEN** the log is repaired
- **THEN** a damaged line in this device's sealed segment is moved out too

#### Scenario: Compacting folds segments
- **WHEN** the log is compacted
- **THEN** the segments are folded into one file and the old ones are set aside
