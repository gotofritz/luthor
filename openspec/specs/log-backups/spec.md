# log-backups Specification

## Purpose

The app backs up the log once a day and keeps every file it writes private to the user. This spec holds when backups are
made and pruned, and what private means. The user-facing description is in `docs/user-guide.md`, "Backups, privacy and the
diagnostics log".

## Requirements

### Requirement: Automatic backups
The first backup SHALL copy the log into an automatic folder named for the stamp and the device. No backup SHALL be made
while the last one is less than a day old and one SHALL be made once it is a day old. Only this device's automatic backups
SHALL count as its last one, not another device's or a compaction's. Nothing SHALL be backed up before there is a log. In a
shared folder every device's file SHALL be in the backup, named for this device.

#### Scenario: The first backup
- **WHEN** the first backup is made
- **THEN** it copies the log into an automatic folder named for the stamp and the device

#### Scenario: Not while recent
- **WHEN** the last backup is less than a day old
- **THEN** none is made

#### Scenario: After a day
- **WHEN** the last backup is a day old
- **THEN** one is made

#### Scenario: Only this device's backups count
- **WHEN** another device's backup, or a compaction's, is the latest
- **THEN** it does not count as this device's last one

#### Scenario: Nothing to back up
- **WHEN** there is no log
- **THEN** nothing is backed up

#### Scenario: A shared folder backup
- **WHEN** the log is in a shared folder
- **THEN** every device's file is in the backup, named for this device

### Requirement: Pruning backups
Pruning SHALL keep the newest 14 automatic backups of this device and the newest 5 compaction backups, leaving other
devices' backups alone. A backup just made SHALL never be the one pruned.

#### Scenario: Automatic backups
- **WHEN** backups are pruned
- **THEN** the newest 14 automatic backups of this device are kept

#### Scenario: Compaction backups
- **WHEN** backups are pruned
- **THEN** the newest 5 compaction backups are kept and other devices' backups are left alone

#### Scenario: The newest survives
- **WHEN** a backup has just been made
- **THEN** it is never the one pruned

### Requirement: Maintenance at start
At start the app SHALL make private what an older build left readable by others. A failure SHALL be recorded in the
diagnostics log and thrown, and while Developer mode is on a start with no backup due SHALL say why none was made.

#### Scenario: Tightening
- **WHEN** maintenance runs
- **THEN** it makes private what an older build left readable by others

#### Scenario: A failure
- **WHEN** a backup fails
- **THEN** it is recorded in the diagnostics log and thrown

#### Scenario: A skipped backup explained
- **WHEN** Developer mode is on and no backup is due
- **THEN** a line says why none was made

### Requirement: Private files
Every file and folder the store writes SHALL be private, folders `0700` and files `0600`: a new log and its directory, a
device file in a new shared folder and the folder, the backups and their folders, and the log copied into a Dropbox folder.
Repair Log SHALL leave the log and its rejected lines private, a compaction the log, the backups and the files it sets aside,
and the compaction handshake files SHALL be private.

#### Scenario: A new log
- **WHEN** a log is made
- **THEN** it is a private file in a private directory

#### Scenario: A device file
- **WHEN** a device file is made in a new shared folder
- **THEN** it and the folder are private

#### Scenario: Backups are private
- **WHEN** a backup is made
- **THEN** the backup and its folders are private

#### Scenario: Repair keeps things private
- **WHEN** the log is repaired
- **THEN** the log and its rejected lines stay private

#### Scenario: A compaction is private
- **WHEN** the log is compacted
- **THEN** the log and the backups are private

#### Scenario: Set-aside files
- **WHEN** a compaction sets files aside
- **THEN** they are private

#### Scenario: Handshake files
- **WHEN** a compaction handshake writes files
- **THEN** they are private

#### Scenario: The copied log
- **WHEN** the log is copied into a Dropbox folder
- **THEN** the copy is private
