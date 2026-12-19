# log-compaction Specification

## Purpose

Settings → This Mac → Compact Log rebuilds the log from the library, so it is fewer events carrying the same library, with the
plan and the reviews carried over. Every Mac stops writing first, through a handshake in the shared folder, and the old log is
backed up. This spec holds what a compaction keeps, refuses and does to the files. The user-facing description is in
`docs/guide.md`, "Compacting the log".

## Requirements

### Requirement: What a compaction keeps
A compaction SHALL keep the library the same, in fewer events, and carry over the plan of the days, the daily review, the blocks
of tasks and untracked blocks (ticked ones included, those of a deleted task not), and a task's mode and entries in order with
their ticks, days and minutes. Imported calendar events SHALL survive in the context they were imported into and stay matched
to their task. The blocks of a finished task SHALL be kept, ticked or not, and the estimate a task was planned with SHALL be
kept when it was estimated again afterwards. The rebuilt library SHALL carry the time of the compaction and a carried-over
review keep its own. An empty library SHALL leave an empty log, and a year of heavy use SHALL compact and keep the days.

#### Scenario: The library is kept
- **WHEN** the log is compacted
- **THEN** the library is the same afterwards, in fewer events

#### Scenario: The plan and the review
- **WHEN** the log is compacted
- **THEN** the plan of the days and the daily review are kept

#### Scenario: Blocks
- **WHEN** the log is compacted
- **THEN** the blocks of tasks and untracked blocks are carried over, those of a deleted task not

#### Scenario: Blocks of a finished task
- **WHEN** a task was done or dropped
- **THEN** its blocks are kept, ticked or not

#### Scenario: Mode and entries
- **WHEN** the log is compacted
- **THEN** the mode and entries of a task are carried over, in order

#### Scenario: Imported events
- **WHEN** the log is compacted
- **THEN** imported calendar events survive in the context they were imported into

#### Scenario: Matched events
- **WHEN** the log is compacted
- **THEN** an imported event stays matched to its task

#### Scenario: A rematched event
- **WHEN** an event was matched to a task that was matched to another one since, and that one is deleted
- **THEN** the event stays unmatched

#### Scenario: The planned estimate
- **WHEN** a task was estimated again after it was planned
- **THEN** the estimate it was planned with is kept

#### Scenario: Times after a compaction
- **WHEN** the log is compacted
- **THEN** the rebuilt library carries the time of the compaction and a carried-over review keeps its own

#### Scenario: An empty library
- **WHEN** the library is empty
- **THEN** the log is left empty

#### Scenario: A year of use
- **WHEN** a year of heavy use is compacted
- **THEN** it compacts and keeps the days

#### Scenario: A cleared start time
- **WHEN** a start time set the old way was cleared by planning the task again
- **THEN** it does not come back

#### Scenario: A finished task's start time
- **WHEN** a start time is left on a task that was done, dropped or handed over
- **THEN** it does not stop a compaction

#### Scenario: Random logs
- **WHEN** a log the app could have written is compacted
- **THEN** compacting never refuses it

### Requirement: What a compaction leaves out
A deleted context's plan and reviews SHALL not be carried over and the compaction SHALL go through. An event the log's replay set
aside SHALL not be carried over to take effect in the rebuilt log. Lines of retired event types SHALL not stop a compaction:
the rebuilt log lacks them and the backup keeps them. A saved state snapshot of the old log SHALL be dropped, as the cursor in it
points into files that are gone, and a Mac's snapshot SHALL sit in its own folder, for the log and the device that made it.

#### Scenario: A deleted context
- **WHEN** a context was deleted
- **THEN** its plan and reviews are not carried over, and the compaction goes through

#### Scenario: An ignored event
- **WHEN** replay set an event aside
- **THEN** it does not take effect in the rebuilt log

#### Scenario: Retired event types
- **WHEN** the log has lines of retired event types
- **THEN** the rebuilt log lacks them and the backup keeps them

#### Scenario: Retired lines are skipped
- **WHEN** the log is read with lines of retired event types
- **THEN** they are skipped as unknown events, not reported as damage, and stay in the file

#### Scenario: The snapshot is dropped
- **WHEN** the log is compacted
- **THEN** a saved snapshot of the old log is dropped

#### Scenario: The snapshot's place
- **WHEN** a snapshot is saved
- **THEN** it sits in its own folder, for the log and the device that made it

### Requirement: Refusing and backing up
The old log and a YAML copy SHALL be kept in a backup folder. An unreadable log SHALL be left as it is and nothing backed up,
and a log with events of a type this build does not know SHALL be refused and left as it is. A device's file that grew since
it was read SHALL not be deleted.

#### Scenario: The old log is backed up
- **WHEN** the log is compacted
- **THEN** the old log and a YAML copy are kept in a backup folder

#### Scenario: An unreadable log
- **WHEN** the log is unreadable
- **THEN** it is left as it is and nothing is backed up

#### Scenario: A newer build's events
- **WHEN** the log has events of a type this build does not know
- **THEN** it is refused and left as it is

#### Scenario: A file that grew
- **WHEN** a device's file grew since it was read
- **THEN** it is not deleted

### Requirement: Compacting a shared folder
In a shared folder every device's file SHALL be replaced by this device's one, and another device's file SHALL be set aside, not
deleted, so events it gained late are not lost.

#### Scenario: One file
- **WHEN** a shared folder is compacted
- **THEN** every device's file is replaced by this device's one

#### Scenario: Another device's file
- **WHEN** a shared folder is compacted
- **THEN** another device's file is set aside, not deleted

### Requirement: The handshake
A compaction in a shared folder SHALL first ask every device to stop writing: a request SHALL be open for every device, the
asker having stopped writing, with none open until one is made, and only one SHALL be open at a time. The asker SHALL wait for
a device that has not answered, an answer SHALL stop the other device writing and count once its events have arrived, and a device
with sealed segments SHALL be one device, its events counted across all its files, the asker waiting while a segment has not
arrived. Finishing or cancelling SHALL close the request and let every device write again, a new one able to follow. A paused
device SHALL not append, and a Mac that is refused SHALL say which Mac is compacting.

#### Scenario: No request at first
- **WHEN** no request has been made
- **THEN** none is open

#### Scenario: A request is open
- **WHEN** a request is made
- **THEN** it is open for every device and the asker has stopped writing

#### Scenario: One at a time
- **WHEN** a request is open
- **THEN** a second is refused

#### Scenario: The asker waits
- **WHEN** a device has not answered
- **THEN** the asker waits for it

#### Scenario: An answer
- **WHEN** a device answers
- **THEN** it stops writing and counts once its events have arrived

#### Scenario: Finishing
- **WHEN** the compaction finishes
- **THEN** the request closes and every device can write again

#### Scenario: Cancelling
- **WHEN** a request is cancelled
- **THEN** it closes and a new one can follow

#### Scenario: A paused device
- **WHEN** a device is paused
- **THEN** it cannot append, and can again afterwards

#### Scenario: The refusal names the Mac
- **WHEN** a Mac is refused
- **THEN** it says which Mac is compacting

#### Scenario: Segments count for one device
- **WHEN** a device has sealed segments
- **THEN** it is one device, its events counted across all its files

#### Scenario: A missing segment
- **WHEN** a segment of the other device has not arrived
- **THEN** the asker keeps waiting

### Requirement: Requests that cannot be trusted
A request nobody finished SHALL be given up after ten minutes so it cannot pause the Macs for good, and an expired request SHALL
not stop a new one. A request whose time cannot be read SHALL be given up at once, one dated far in the future too. A request
whose id could reach outside the folder SHALL be ignored, and one made with an id that is not plain refused.

#### Scenario: An old request expires
- **WHEN** a request is ten minutes old and unfinished
- **THEN** it is given up

#### Scenario: An expired request is replaced
- **WHEN** a request has expired
- **THEN** a new one is not stopped

#### Scenario: An unreadable time
- **WHEN** a request's time cannot be read
- **THEN** it is given up at once

#### Scenario: A future time
- **WHEN** a request is dated far in the future
- **THEN** it is given up

#### Scenario: A traversing id
- **WHEN** a request's id could reach outside the folder
- **THEN** it is ignored

#### Scenario: A bad id
- **WHEN** a request is made with an id that is not plain
- **THEN** it is refused

### Requirement: Compacting from the window
On this Mac only a compaction SHALL run at once and report the backup and the events before and after, and a failure SHALL be
reported. With a shared folder it SHALL wait for the other Mac, which stops writing when it sees the request. Finishing SHALL
rebuild the log once and let the other Mac write again, and it SHALL not go ahead while a Mac has not answered, unless forced.
A failed rebuild SHALL give up the request, so every Mac writes again, and say why, and a request another Mac left open SHALL be
cancellable from here, this Mac writing again.

#### Scenario: Only this Mac
- **WHEN** the log is on this Mac only
- **THEN** it runs at once and reports the backup and the events before and after

#### Scenario: A failure is reported
- **WHEN** a compaction fails
- **THEN** it is reported

#### Scenario: Waiting for the other Mac
- **WHEN** there is a shared folder
- **THEN** it waits for the other Mac, which stops writing when it sees the request

#### Scenario: Rebuilding once
- **WHEN** the compaction finishes
- **THEN** the log is rebuilt once and the other Mac writes again

#### Scenario: Not unless forced
- **WHEN** a Mac has not answered
- **THEN** it does not go ahead, unless forced

#### Scenario: A failed rebuild
- **WHEN** the rebuild fails
- **THEN** the request is given up, every Mac writes again, and it says why

#### Scenario: A left-over request
- **WHEN** another Mac left a request open
- **THEN** it can be cancelled from here, and this Mac writes again
