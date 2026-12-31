# sync Specification

## Purpose

Several Macs share one folder, each writing only its own file, and every Mac reads the merge of all of them, so the sync service
never has a conflict to make and every Mac shows the same result. This spec holds how the device files are written and read.
The user-facing description is in `docs/user-guide.md`, "The same tasks on several Macs".

## Requirements

### Requirement: Each Mac writes its own file
A device SHALL append to its own file only and never rewrite another device's file. A device ID that is not safe in a file name
SHALL be made safe. Two Macs with the same host name SHALL still write their own files.

#### Scenario: Its own file only
- **WHEN** a device appends
- **THEN** it appends to its own file only

#### Scenario: Other files are left alone
- **WHEN** a device writes
- **THEN** it never rewrites another device's file

#### Scenario: A safe file name
- **WHEN** a device ID is not safe in a file name
- **THEN** it is made safe

#### Scenario: The same host name
- **WHEN** two Macs have the same host name
- **THEN** they still write their own files

#### Scenario: No conflicts to make
- **WHEN** two Macs write
- **THEN** each writes only its own file, so the sync service never has a conflict to make

### Requirement: Reading the folder
Reading SHALL merge the files of every device, a folder that does not exist yet being an empty log, and files that are not
device logs being ignored. A conflict copy made by the sync service SHALL be read like any device file and its events count
once. Another device's half-synced last line SHALL be skipped until the rest arrives, but a damaged line that is not the tail
SHALL be an error, never skipped, and a damaged tail in the device's own file SHALL be an error.

#### Scenario: Merging every device
- **WHEN** the folder is read
- **THEN** the files of every device are merged

#### Scenario: A missing folder is empty
- **WHEN** the folder does not exist yet
- **THEN** it is an empty log

#### Scenario: Other files
- **WHEN** the folder holds files that are not device logs
- **THEN** they are ignored

#### Scenario: A conflict copy
- **WHEN** the sync service made a conflict copy
- **THEN** it is read like any device file and its events count once

#### Scenario: A half-synced tail
- **WHEN** another device's last line is half synced
- **THEN** it is skipped until the rest arrives

#### Scenario: A damaged line in the middle
- **WHEN** a damaged line is not the tail
- **THEN** it is an error, never skipped

#### Scenario: A damaged own tail
- **WHEN** the device's own file has a damaged tail
- **THEN** it is an error

### Requirement: Two Macs converge
A task captured on one Mac SHALL show on the other after it reloads, and completing it there SHALL complete it on the first.
Tasks captured on both Macs while apart SHALL be on both, in the same order, once the files meet. A Mac that opens the folder
later SHALL see everything written so far.

#### Scenario: A task reaches the other Mac
- **WHEN** a task is captured on one Mac
- **THEN** it shows on the other after it reloads

#### Scenario: A completion comes back
- **WHEN** the task is completed on the other Mac
- **THEN** it is completed on the first

#### Scenario: Offline edits converge
- **WHEN** tasks are captured on both Macs while apart
- **THEN** they are on both, in the same order, once the files meet

#### Scenario: A new Mac sees the history
- **WHEN** a Mac opens the folder later
- **THEN** it sees everything written so far
