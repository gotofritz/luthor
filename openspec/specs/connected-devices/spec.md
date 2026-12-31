# connected-devices Specification

## Purpose

With a shared folder, Settings → This Mac → Connected devices lists each Mac that has a log file there, and lets the user
disconnect one that is no longer used, so its log stops being read and kept. A disconnected Mac can rejoin or start fresh. The
user-facing description is in `docs/user-guide.md`, "Connected devices".

## Requirements

### Requirement: Listing the devices
Each device SHALL be listed once, with its files, its events and whether it is this Mac. Its last activity SHALL be the time of
its newest event, or else the date of its newest file. A conflicted copy SHALL count for its device, a retired device SHALL not
be listed, and a missing folder SHALL have no devices. Without a shared folder there SHALL be nothing to list or disconnect.

#### Scenario: Each device is listed
- **WHEN** the folder has files of several devices
- **THEN** each is listed once, with its files, its events and where it is this Mac

#### Scenario: Last activity
- **WHEN** a device's last activity is asked for
- **THEN** it is the time of the newest event, or else the date of the newest file

#### Scenario: Conflicts and retired devices
- **WHEN** a device has a conflicted copy or is retired
- **THEN** the copy counts for its device and a retired device is not listed

#### Scenario: A missing folder
- **WHEN** the folder is missing
- **THEN** it has no devices

#### Scenario: No shared folder
- **WHEN** there is no shared folder
- **THEN** there is nothing to list or disconnect

#### Scenario: The list in the window
- **WHEN** the list is shown
- **THEN** it shows every Mac that has a file there, and which one this is

### Requirement: Setting a device's files aside
Setting a device's files aside SHALL rename them, its segments and conflicted copies too, and touch no other.

#### Scenario: Files set aside
- **WHEN** a device's files are set aside
- **THEN** they are renamed, segments and conflicted copies too, and no other device's are touched

### Requirement: Disconnecting a device
A compaction SHALL be able to name the devices it retires: the request names them, and a request that names none reads as
before. The asker SHALL not wait for a device it retires but SHALL wait for the others. The compaction SHALL keep the library,
set the retired device's file aside and record the retirement, and this Mac SHALL not retire itself, nothing being changed. The
device that cancelled a request SHALL be able to be told.

#### Scenario: The request names them
- **WHEN** a request retires devices
- **THEN** it names them, and a request that names none reads as before

#### Scenario: No waiting for the retired
- **WHEN** a device is retired
- **THEN** the asker does not wait for it but waits for the others

#### Scenario: Who cancelled
- **WHEN** a device cancels a request
- **THEN** it can be told

#### Scenario: The compaction retires
- **WHEN** a compaction retires a device
- **THEN** it keeps the library, sets the device's file aside and records the retirement

#### Scenario: No self-retirement
- **WHEN** this Mac is named to retire itself
- **THEN** it is refused and nothing is changed

### Requirement: Retired devices
A device's retirement SHALL be a private record in the shared folder that reads back and is removed by forgetting. A folder with
no record SHALL have no retired device, a record that cannot be read SHALL be skipped, and a record under another name SHALL not
be taken for it. The events of a retired device SHALL not be read, its segments and conflicted copies either, while a device
whose name starts like the retired one is still read. Forgetting the record SHALL bring the device's events back, and a reader
that had read the device's file SHALL start again when it is retired. A retired device SHALL not append, and say why, and the
compaction handshake SHALL not wait for it.

#### Scenario: A record round trips
- **WHEN** a retirement is recorded
- **THEN** it is a private file that reads back, and forgetting removes it

#### Scenario: Nothing retired
- **WHEN** a folder has no records
- **THEN** no device is retired

#### Scenario: Damaged records
- **WHEN** a record cannot be read, or is under another name
- **THEN** it is skipped, and not taken for the device

#### Scenario: Its files are not read
- **WHEN** a device is retired
- **THEN** its events, segments and conflicted copies are not read

#### Scenario: A similar name
- **WHEN** a device's name starts like the retired one
- **THEN** it is still read

#### Scenario: Forgetting brings them back
- **WHEN** the record is forgotten
- **THEN** the device's events are read again

#### Scenario: A reader starts again
- **WHEN** a device the reader had read is retired
- **THEN** the reader starts again

#### Scenario: A retired device cannot append
- **WHEN** a retired device appends
- **THEN** it cannot, and says why

#### Scenario: The handshake does not wait for it
- **WHEN** a compaction asks every device to stop
- **THEN** it does not wait for a retired device

### Requirement: Confirming a disconnection
A device that wrote within thirty days SHALL need its name typed before it is disconnected, and an older one SHALL not. Without
the name nothing SHALL happen.

#### Scenario: A recent device
- **WHEN** a device wrote within thirty days
- **THEN** its name is typed first, and an older one needs none

#### Scenario: Not without the name
- **WHEN** a recently used Mac is disconnected without its name
- **THEN** nothing happens

#### Scenario: An unused Mac
- **WHEN** an unused Mac is disconnected
- **THEN** its tasks stay and its file is set aside

### Requirement: Declining and clashing disconnections
This Mac SHALL not disconnect itself. A Mac that is alive SHALL be able to say no, and the Mac that asked SHALL be able to go
ahead anyway. When two Macs disconnect each other at once exactly one SHALL stay connected.

#### Scenario: No self-disconnect
- **WHEN** this Mac is asked to disconnect itself
- **THEN** it cannot

#### Scenario: A Mac that is alive can decline
- **WHEN** a Mac that is alive is asked to disconnect
- **THEN** it says no, and the Mac that asked can go ahead anyway

#### Scenario: Two Macs kick each other
- **WHEN** two Macs disconnect each other at once
- **THEN** exactly one of them stays connected

### Requirement: A disconnected Mac
A Mac that was disconnected SHALL write nothing until it chooses and SHALL not start a compaction or a disconnect. Rejoining
SHALL bring its offline changes back. Starting fresh SHALL set the Mac's own files aside, keep its record in the list and delete
nothing, and SHALL do nothing with no disconnection. Forgetting a disconnected device SHALL take it off the list and read its
files again.

#### Scenario: Nothing until it chooses
- **WHEN** a Mac was disconnected
- **THEN** it writes nothing until it chooses, and rejoining brings its offline changes back

#### Scenario: Starts nothing
- **WHEN** a Mac was disconnected
- **THEN** it does not start a compaction or a disconnect

#### Scenario: Starting fresh
- **WHEN** a disconnected Mac starts fresh
- **THEN** its own files are set aside, its record stays in the list and nothing is deleted

#### Scenario: Starting fresh without a disconnection
- **WHEN** a Mac that was not disconnected starts fresh
- **THEN** nothing happens

#### Scenario: Forgetting
- **WHEN** a disconnected device is forgotten
- **THEN** it leaves the list and its files are read again
