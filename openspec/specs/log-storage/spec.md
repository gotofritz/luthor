# log-storage Specification

## Purpose

The log lives in a place the user chose on each Mac, Dropbox or the Home Folder, and each Mac is its own device with an ID
of its own. This spec holds how the place is chosen, prepared and checked and how a Mac's device is named. The user-facing
description is in `docs/user-guide.md`, "Where your data lives".

## Requirements

### Requirement: The place of the log
Dropbox SHALL default to `Dropbox/backups/Luthor` in the home folder and point the log at its folder, falling back to the
default one when none is written; the Home Folder SHALL change nothing, so the log stays at its default place. A choice
written down SHALL read back the same, the Home Folder keeping the Dropbox folder it had, and no choice SHALL read as unset.

#### Scenario: The default Dropbox folder
- **WHEN** Dropbox is chosen with no folder
- **THEN** it defaults to `Dropbox/backups/Luthor` in the home folder

#### Scenario: Dropbox points the log
- **WHEN** Dropbox is chosen
- **THEN** the log is pointed at its folder

#### Scenario: The Home Folder
- **WHEN** the Home Folder is chosen
- **THEN** the log stays at its default place

#### Scenario: A choice round trips
- **WHEN** a choice is written down
- **THEN** it reads back the same

#### Scenario: The Home Folder keeps the Dropbox folder
- **WHEN** the Home Folder choice is read back
- **THEN** it keeps the Dropbox folder it had

#### Scenario: No choice
- **WHEN** nothing is written down
- **THEN** the choice is unset

#### Scenario: Dropbox without a folder
- **WHEN** Dropbox is written with no folder
- **THEN** it falls back to the default one

### Requirement: Preparing the place
Dropbox SHALL create its folder and the ones above it, copy the Home Folder log in as this device's file and leave the
original, and never overwrite a file of this device that is already there. The Home Folder SHALL create nothing, and a
folder that cannot be made SHALL be an error.

#### Scenario: Dropbox creates its folder
- **WHEN** Dropbox is prepared
- **THEN** its folder and the ones above it are made

#### Scenario: The Home log is copied in
- **WHEN** Dropbox is prepared and a Home Folder log exists
- **THEN** it is copied in as this device's file, and the original is left

#### Scenario: An existing device file
- **WHEN** a file of this device is already there
- **THEN** it is never overwritten

#### Scenario: The Home Folder creates nothing
- **WHEN** the Home Folder is prepared
- **THEN** nothing is created

#### Scenario: An unmakeable folder
- **WHEN** a folder cannot be made
- **THEN** it is an error

### Requirement: Checking the folder
A folder inside a folder Dropbox marks as its own SHALL be synced and name that Dropbox, and one with no Dropbox above it
SHALL be only a local folder. A folder that is gone SHALL be reported missing, even inside Dropbox, and so SHALL a file where
the folder should be. The Home Folder SHALL have no folder to check.

#### Scenario: Inside Dropbox
- **WHEN** a folder is inside a folder Dropbox marks as its own
- **THEN** it is synced, and names that Dropbox

#### Scenario: Not in Dropbox
- **WHEN** a folder has no Dropbox above it
- **THEN** it is only a local folder

#### Scenario: A missing folder
- **WHEN** a folder is gone
- **THEN** it is reported missing, even inside Dropbox

#### Scenario: A file in its place
- **WHEN** a file is where the folder should be
- **THEN** it is reported missing

#### Scenario: Local only
- **WHEN** the Home Folder is checked
- **THEN** there is no folder to check

### Requirement: Choosing the place in the window
The app SHALL ask where to keep the log, offering Dropbox with its default folder preselected. Choosing Dropbox SHALL make its
folders, remember the choice and stop asking, and choosing the Home Folder SHALL remember the choice and make no folder. A
path starting with `~/` SHALL be taken from the home folder. Dropbox with no folder typed SHALL be refused, and a folder that
cannot be made SHALL be refused with a message, nothing being remembered in either case. A place already chosen SHALL not be
asked for again and SHALL start the drafts, and one set by the environment SHALL never be asked for.

#### Scenario: Asking
- **WHEN** no place has been chosen
- **THEN** it asks, offering Dropbox with its default folder

#### Scenario: Choosing Dropbox
- **WHEN** Dropbox is chosen
- **THEN** its folders are made, the choice remembered and asking stops

#### Scenario: Choosing the Home Folder
- **WHEN** the Home Folder is chosen
- **THEN** the choice is remembered and no folder is made

#### Scenario: A tilde
- **WHEN** a path starts with `~/`
- **THEN** it is taken from the home folder

#### Scenario: A blank folder
- **WHEN** Dropbox is chosen with no folder typed
- **THEN** it is refused and nothing is remembered

#### Scenario: A folder that cannot be made in the window
- **WHEN** a folder cannot be made
- **THEN** it is refused with a message and nothing is remembered

#### Scenario: A chosen place is kept
- **WHEN** a place was already chosen
- **THEN** it is not asked for again, and starts the drafts

#### Scenario: The environment's place
- **WHEN** the environment sets the place
- **THEN** it is never asked for

### Requirement: The folder warning
A folder that is not in a real Dropbox SHALL be accepted with a warning that the tasks stay on this Mac, and one inside a
real Dropbox SHALL have none. A folder that disappears SHALL be noticed when the status is refreshed, and a saved folder
SHALL be checked when Luthor starts. The Home Folder SHALL have nothing to warn about.

#### Scenario: Outside Dropbox
- **WHEN** a folder is not in a real Dropbox
- **THEN** it is accepted, with a warning

#### Scenario: Inside Dropbox quietly
- **WHEN** a folder is inside a real Dropbox
- **THEN** there is no warning

#### Scenario: A folder that disappears
- **WHEN** a folder disappears
- **THEN** it is noticed when the status is refreshed

#### Scenario: A saved folder is checked
- **WHEN** Luthor starts
- **THEN** a saved folder is checked

#### Scenario: The Home Folder is quiet
- **WHEN** the Home Folder is in use
- **THEN** there is nothing to warn about

### Requirement: The configuration
The log path SHALL come from `LUTHOR_LOG`, defaulting to `.luthor` in the home folder, and the shared folder from
`LUTHOR_SYNC_DIR`, unset without it. With a shared folder the log SHALL live in it, and without one it SHALL be one file.
The environment SHALL win over the chosen place and say whether it sets the place; a chosen Dropbox SHALL put the log in
its folder and the Home Folder SHALL keep the default log.

#### Scenario: The log path
- **WHEN** `LUTHOR_LOG` is set
- **THEN** the log path comes from it

#### Scenario: The default log path
- **WHEN** it is not set
- **THEN** the log path defaults to `.luthor` in the home folder

#### Scenario: The sync folder
- **WHEN** `LUTHOR_SYNC_DIR` is set
- **THEN** the shared folder comes from it, and is unset without it

#### Scenario: The log in the shared folder
- **WHEN** there is a shared folder
- **THEN** the log lives in it, and is one file without one

#### Scenario: A chosen place
- **WHEN** Dropbox or the Home Folder is chosen
- **THEN** the log is in its folder, or the default log is kept

#### Scenario: The environment wins
- **WHEN** the environment sets a place
- **THEN** it wins over the chosen place, and says so

### Requirement: The device
The device ID SHALL come from `LUTHOR_DEVICE_ID` and win over the host name and the machine ID, defaulting to `local`. In a
shared folder a device SHALL have a name of its own, ending with a part of the machine ID, so two Macs with the same host
name are different devices. A saved device name SHALL keep the device when the host name changes, and the machine ID alone
SHALL name the device without a host name. Without a shared folder the device SHALL stay local whatever the machine ID.

#### Scenario: From the environment
- **WHEN** `LUTHOR_DEVICE_ID` is set
- **THEN** the device ID comes from it, and wins over the host name and the machine ID

#### Scenario: The default device
- **WHEN** it is not set
- **THEN** the device ID is `local`

#### Scenario: A name in a shared folder
- **WHEN** there is a shared folder
- **THEN** the device has its own name, ending with a part of the machine ID

#### Scenario: Same host name
- **WHEN** two Macs have the same host name
- **THEN** they are different devices

#### Scenario: A saved name
- **WHEN** the host name changes
- **THEN** a saved device name keeps the device

#### Scenario: The machine ID alone
- **WHEN** there is no host name
- **THEN** the machine ID names the device

#### Scenario: Local without a shared folder
- **WHEN** there is no shared folder
- **THEN** the device stays local whatever the machine ID

### Requirement: The machine ID
A Mac's own ID SHALL be made once and kept: the one saved earlier SHALL be used with nothing new made or saved, and with
none saved a new one SHALL be made and saved.

#### Scenario: A saved ID
- **WHEN** an ID was saved
- **THEN** it is used and nothing new is made

#### Scenario: A new ID
- **WHEN** none is saved
- **THEN** a new one is made and saved
