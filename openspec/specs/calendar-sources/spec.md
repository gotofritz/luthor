# calendar-sources Specification

## Purpose

A subscribed calendar is a name, a context and a secret address that this Mac fetches and imports in one action, by hand
or by itself every so many minutes. The address is held in the Keychain and nowhere else. This spec holds how a source is
added, refreshed and kept. The user-facing description is in `docs/user-guide.md`, "Subscribing to a calendar by its address".

## Requirements

### Requirement: Adding a source
A source SHALL be listed with its name and context, its address being held by the vault only, and a `webcal` address SHALL
be kept as `https`. A blank name, a name already used, an address that is not a web address or a missing context SHALL be
refused, with a refusal that says why and adds nothing. Removing a source SHALL forget its address and tell the app.

#### Scenario: Listed
- **WHEN** a source is added
- **THEN** its name and context are listed, and its address is held by the vault only

#### Scenario: A webcal address
- **WHEN** a `webcal` address is given
- **THEN** it is kept as `https`

#### Scenario: Refused
- **WHEN** the name is blank or used, the address is not a web address or the context is missing
- **THEN** the source is refused

#### Scenario: A refusal says why
- **WHEN** a source is refused
- **THEN** the refusal says why and adds nothing

#### Scenario: Removing forgets
- **WHEN** a source is removed
- **THEN** its address is forgotten and the app is told

### Requirement: Refreshing a source
Refreshing SHALL fetch and import in one action, the events going in under the source's name and landing in the context the
source feeds. A file with no events SHALL say so and write nothing. A source whose address this Mac does not hold SHALL not
be refreshed, a source not listed SHALL be ignored, and a context deleted since SHALL report the failure and write nothing.

#### Scenario: Events go in under the name
- **WHEN** a source is refreshed
- **THEN** the events go in under the source's name

#### Scenario: An empty calendar
- **WHEN** a source has no events
- **THEN** it says so and writes nothing

#### Scenario: No address on this Mac
- **WHEN** this Mac does not hold the address
- **THEN** the source cannot be refreshed

#### Scenario: An unknown source
- **WHEN** a source is not listed
- **THEN** it is ignored

#### Scenario: The context is gone
- **WHEN** the source's context was deleted since
- **THEN** the failure is reported and nothing is written

### Requirement: A source in the window
One Refresh SHALL bring a source's events onto their days, the address never reaching the log. Refreshing again after the
source dropped an event SHALL update the rest and offer to remove it. The events SHALL land in the context the source feeds,
not the one shown. A source SHALL survive a relaunch and refresh from the address the Mac kept. A refresh that fails SHALL
change nothing and say so without giving the address away. Removing a source SHALL forget its address, the events it
brought staying.

#### Scenario: A refresh brings events
- **WHEN** a source is refreshed
- **THEN** its events are on their days and the address is not in the log

#### Scenario: A refresh offers removal
- **WHEN** the source dropped an event and is refreshed again
- **THEN** the rest is updated and removal of the event is offered

#### Scenario: The source's context
- **WHEN** a source is refreshed
- **THEN** its events land in the context it feeds, not the one shown

#### Scenario: A source survives a relaunch
- **WHEN** the app is relaunched
- **THEN** the source is still there and refreshes from the address the Mac kept

#### Scenario: A failed refresh
- **WHEN** a refresh fails
- **THEN** nothing changes, and it says so without giving the address away

#### Scenario: Removing a source
- **WHEN** a source is removed
- **THEN** its address is forgotten and the events it brought stay

### Requirement: Refreshing automatically
A new source SHALL not refresh by itself and SHALL refresh every 60 minutes once it does. A source kept before refreshing
existed SHALL still decode with the defaults, and the tick and the minutes SHALL survive being kept and read back. They
SHALL be kept per Mac, the app being told so, and minutes outside what makes sense SHALL be held to it. A source not listed
SHALL be ignored.

#### Scenario: Defaults
- **WHEN** a source is new
- **THEN** it does not refresh by itself, and would every 60 minutes

#### Scenario: An older source
- **WHEN** a source kept before refreshing existed is read
- **THEN** it decodes with the defaults

#### Scenario: Kept and read back
- **WHEN** the tick and the minutes are kept
- **THEN** they survive being read back

#### Scenario: Kept per Mac
- **WHEN** the tick or the minutes change
- **THEN** it is kept and the app is told so it keeps it on this Mac

#### Scenario: The minutes are held
- **WHEN** the minutes are outside what makes sense
- **THEN** they are held to it

#### Scenario: An unlisted source
- **WHEN** a source that is not listed is set
- **THEN** it is ignored

### Requirement: When a refresh runs
A source that is not ticked SHALL never be fetched, and a ticked one SHALL be fetched and imported as a manual import
would, once its minutes have passed. A manual refresh SHALL count, so the next automatic one is an interval after it, each
ticked source keeping its own interval. Unchanged events SHALL write nothing.

#### Scenario: Not ticked
- **WHEN** a source is not ticked
- **THEN** it is never fetched

#### Scenario: Fetched and imported
- **WHEN** a ticked source is due
- **THEN** it is fetched and imported as a manual import would

#### Scenario: Waiting for the interval
- **WHEN** the minutes have not passed
- **THEN** it is not fetched again

#### Scenario: Unchanged writes nothing
- **WHEN** the events have not changed
- **THEN** nothing is written

#### Scenario: A manual refresh counts
- **WHEN** a source is refreshed by hand
- **THEN** the next automatic refresh is an interval after it

#### Scenario: Own intervals
- **WHEN** several sources are ticked
- **THEN** each keeps its own interval

### Requirement: A failed automatic refresh
A failing automatic refresh SHALL show nothing in the window, be reported in the diagnostics log and be tried again at the
next interval and not before. An address this Mac does not hold, and an empty calendar, SHALL be diagnosed too and write
nothing.

#### Scenario: Quietly diagnosed
- **WHEN** an automatic refresh fails
- **THEN** it is in the diagnostics log, with no message for the window

#### Scenario: Tried again later
- **WHEN** an automatic refresh fails
- **THEN** it is tried again at the next interval, and not before

#### Scenario: No address on this Mac, automatically
- **WHEN** the address is not held on this Mac
- **THEN** it is diagnosed without a message

#### Scenario: An empty calendar, automatically
- **WHEN** the calendar is empty
- **THEN** it is diagnosed and nothing is written

### Requirement: Events the calendar no longer has
A refresh SHALL never remove an event by itself, and the event SHALL stay on its day. It SHALL be offered for removal until
the user confirms, a later refresh that finds nothing missing SHALL withdraw the offer, and keeping them all SHALL dismiss
it. Removing the source SHALL drop its offer, and a failed fetch SHALL keep the offer made before it.

#### Scenario: Stays on its day
- **WHEN** the calendar no longer has an event
- **THEN** nothing is removed by itself

#### Scenario: Offered
- **WHEN** the calendar no longer has an event
- **THEN** it is offered for removal until the user confirms

#### Scenario: Withdrawn
- **WHEN** a later refresh finds nothing missing
- **THEN** the offer is withdrawn

#### Scenario: Keep all
- **WHEN** the user keeps them all
- **THEN** the offer is dismissed

#### Scenario: Removing the source drops the offer
- **WHEN** the source is removed
- **THEN** its offer is dropped

#### Scenario: A failed fetch keeps the offer
- **WHEN** a fetch fails
- **THEN** the offer made before it stays
