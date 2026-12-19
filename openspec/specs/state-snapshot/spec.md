# state-snapshot Specification

## Purpose

The replayed state is saved on this Mac so the next start goes on from it and reads only what was written since. It is a
disposable cache: never synced, and the log is read whole whenever it cannot be trusted. This spec holds what the snapshot
holds and when it is used.

## Requirements

### Requirement: The snapshot file
A snapshot saved SHALL come back whole, and the state it holds SHALL be the state a replay of the golden log makes, in every
field. No file SHALL be no snapshot, a file that is not a snapshot SHALL be no snapshot and saving SHALL write over it, and
a snapshot of another log SHALL be no snapshot of this one. A snapshot saved by an older reducer SHALL not be trusted: the
golden one MUST still decode to what it replays to. A snapshot SHALL be as private as the log, the file `0600` and its
folder `0700`, and removing it SHALL leave none, removing none being fine.

#### Scenario: Saved and loaded
- **WHEN** a snapshot is saved
- **THEN** it comes back whole

#### Scenario: The golden state survives
- **WHEN** the golden log is replayed
- **THEN** the state a snapshot holds is the same in every field

#### Scenario: No file
- **WHEN** there is no file
- **THEN** there is no snapshot

#### Scenario: Garbage
- **WHEN** a file is not a snapshot
- **THEN** it is no snapshot, and saving writes over it

#### Scenario: Another log
- **WHEN** a snapshot is of another log
- **THEN** it is no snapshot of this one

#### Scenario: A private snapshot
- **WHEN** a snapshot is saved
- **THEN** the file is `0600` and its folder `0700`

#### Scenario: Removing
- **WHEN** a snapshot is removed
- **THEN** none is left, and removing none is fine

#### Scenario: The golden fixture
- **WHEN** a snapshot saved by an older reducer is read
- **THEN** it is not trusted unless the golden one still decodes to what it replays to

### Requirement: Starting from the snapshot
The next start SHALL go on from the snapshot and read only what was written since, across a rotation of the file that was
read. An edit of another Mac that sorts before the snapshot SHALL be put in its place, not on top. A log that was replaced
SHALL be read afresh whatever the snapshot says, and a damaged snapshot SHALL be ignored and the log read whole. A damaged
line read before the snapshot SHALL still be reported after it, and without a snapshot file the app SHALL read the log as it
always did.

#### Scenario: Only what is new
- **WHEN** the app starts with a snapshot
- **THEN** it reads only what was written since

#### Scenario: Across a rotation
- **WHEN** the file that was read has been rotated
- **THEN** it goes on across the rotation

#### Scenario: A late edit
- **WHEN** an edit of another Mac sorts before the snapshot
- **THEN** it is put in its place, not on top

#### Scenario: A replaced log
- **WHEN** the log was replaced
- **THEN** it is read afresh, whatever the snapshot says

#### Scenario: A damaged snapshot
- **WHEN** the snapshot file is damaged
- **THEN** it is ignored and the log is read whole

#### Scenario: A damaged line is still reported
- **WHEN** a damaged line was read before the snapshot
- **THEN** it is still reported after it

#### Scenario: No snapshot file
- **WHEN** there is no snapshot file
- **THEN** nothing changes
