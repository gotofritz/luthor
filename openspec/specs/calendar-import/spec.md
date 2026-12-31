# calendar-import Specification

## Purpose

An `.ics` file is read into a context as imported events, which Today and the day calendar draw. This spec holds how a
file is parsed, how repeating events are expanded and moved into the user's time zone, how events are written to and read
from the log, and how an import is run from the window. The user-facing description is in `docs/user-guide.md`, "Importing a
calendar".

## Requirements

### Requirement: Reading an event
The parser SHALL give each event its UID, title and times: a UTC start and end as they are, a start with a zone keeping
the zone name and wall-clock time, a start with no zone as floating, and a date-only start as an all-day event. A
`DURATION` SHALL stand in for an end, read in weeks, days, hours and minutes.

#### Scenario: A timed event in UTC
- **WHEN** an event has a UTC start and end
- **THEN** it gives its UID, title and times

#### Scenario: A start with a time zone
- **WHEN** a start has a `TZID`
- **THEN** it keeps the zone name and the wall-clock time

#### Scenario: A floating start
- **WHEN** a start has no zone
- **THEN** it is floating

#### Scenario: An all-day event
- **WHEN** a start is a date only
- **THEN** the event is all-day

#### Scenario: A duration
- **WHEN** an event has a duration and no end
- **THEN** the duration stands in for the end

#### Scenario: Duration units
- **WHEN** a duration is read
- **THEN** weeks, days, hours and minutes are understood

### Requirement: Reading the file
Long lines folded onto the next line SHALL be joined, escaped commas, semicolons, backslashes and newlines in text SHALL
be unescaped, and a property SHALL be found whatever its case and parameters. Bare line feeds SHALL work as line breaks
and a missing summary SHALL be empty. Events SHALL come back in the order of the file, one with no UID or no usable start
SHALL be left out, things in a calendar that are not events (an alarm inside an event too) SHALL be ignored, and text that
is not a calendar SHALL give no events.

#### Scenario: Folded lines
- **WHEN** a long line is folded onto the next
- **THEN** the lines are joined

#### Scenario: Escaped text
- **WHEN** text has escaped commas, semicolons, backslashes or newlines
- **THEN** they are unescaped

#### Scenario: Property names
- **WHEN** a property is written in any case or has parameters
- **THEN** it is found

#### Scenario: Bare line feeds
- **WHEN** the file has bare line feeds
- **THEN** they work as line breaks, and a missing summary is empty

#### Scenario: Order
- **WHEN** a file has several events
- **THEN** they come back in the order of the file

#### Scenario: Unusable events
- **WHEN** an event has no UID or no usable start
- **THEN** it is left out

#### Scenario: Other components
- **WHEN** a calendar holds things that are not events
- **THEN** they are ignored, including an alarm inside an event

#### Scenario: Not a calendar
- **WHEN** the text is not a calendar
- **THEN** it gives no events

### Requirement: Repeats and cancellations in the file
An override of one occurrence SHALL carry its `RECURRENCE-ID`, an event with a repeat rule SHALL be marked recurring, and a
cancelled event SHALL be marked so. The parser SHALL keep the rule, the dates taken out and the `RECURRENCE-ID` as a
date, and a rule that is not understood SHALL be marked recurring with no rule.

#### Scenario: An overridden occurrence
- **WHEN** one occurrence of a repeating event is overridden
- **THEN** the override carries its `RECURRENCE-ID`

#### Scenario: A recurring event
- **WHEN** an event has a repeat rule
- **THEN** it is marked recurring

#### Scenario: A cancelled event
- **WHEN** an event is cancelled
- **THEN** it is marked so

#### Scenario: The parts of a repeat
- **WHEN** a repeating event is parsed
- **THEN** the rule, the dates taken out and the `RECURRENCE-ID` as a date are kept

#### Scenario: An unreadable rule
- **WHEN** a rule is not understood
- **THEN** the event is marked recurring but has no rule

### Requirement: The days of a rule
A rule SHALL give its days: simple daily and weekly rules, monthly and yearly rules that pick days in the month, and the
week SHALL start on the day `WKST` names. A monthly rule on the 31st SHALL skip the months with fewer days, and a yearly
rule on 29 February SHALL fall in leap years only.

#### Scenario: Simple rules
- **WHEN** a daily or weekly rule is expanded
- **THEN** it gives the days of the rule

#### Scenario: Monthly rules
- **WHEN** a monthly or yearly rule picks days in the month
- **THEN** it gives those days

#### Scenario: The 31st
- **WHEN** a monthly rule is on the 31st
- **THEN** it skips the months with fewer days

#### Scenario: Leap day
- **WHEN** a yearly rule is on 29 February
- **THEN** it falls in leap years only

#### Scenario: The week start
- **WHEN** a rule names `WKST`
- **THEN** the week starts on that day

### Requirement: Expanding repeats
Expanding a file SHALL replace each repeating event with its occurrences in a range. An endless rule SHALL stop at the end
of the range and occurrences before the range SHALL be left out but still count towards `COUNT`. Each occurrence SHALL
keep the time and length of the first, an event that runs past midnight SHALL end the same distance after its start, an
all-day event SHALL repeat as whole days and a duration SHALL be kept. An occurrence SHALL be named by its start as the
file would write it. An event that does not repeat SHALL come through as it is.

#### Scenario: Stops at the range
- **WHEN** an endless rule is expanded
- **THEN** it stops at the end of the range

#### Scenario: Before the range
- **WHEN** occurrences fall before the range
- **THEN** they are left out but still count towards `COUNT`

#### Scenario: Time and length kept
- **WHEN** a repeat is expanded
- **THEN** each occurrence keeps the time and length of the first

#### Scenario: Past midnight
- **WHEN** an event runs past midnight
- **THEN** it still ends the same distance after its start

#### Scenario: Repeating all-day
- **WHEN** an all-day event repeats
- **THEN** it repeats as whole days, with the end after its last day

#### Scenario: A duration is kept
- **WHEN** a repeating event has a duration
- **THEN** it is kept

#### Scenario: The occurrence name
- **WHEN** an occurrence is named
- **THEN** it is named by its start as the file would write it

#### Scenario: A plain event
- **WHEN** an event does not repeat
- **THEN** it comes through as it is

#### Scenario: An unreadable rule stays
- **WHEN** a rule is not understood
- **THEN** it leaves the one event and is counted

#### Scenario: Expanded events are counted
- **WHEN** repeating events are expanded
- **THEN** they are counted

### Requirement: Exceptions to a repeat
A date in `EXDATE` SHALL not be an occurrence, several dates in one line and several lines all removing, and a whole day
SHALL remove the occurrence of an all-day event. An override SHALL replace its occurrence under the same occurrence name,
a cancelled override SHALL take its occurrence off, and an override SHALL find its occurrence whatever zone it is written
in. An override of another event with the same UID elsewhere SHALL not touch the event, and an override whose occurrence
the rule does not give SHALL stay as an event of its own.

#### Scenario: A date taken out
- **WHEN** a date is in `EXDATE`
- **THEN** it is not an occurrence

#### Scenario: Several dates taken out
- **WHEN** several dates, or several `EXDATE` lines, are given
- **THEN** all of them remove

#### Scenario: A day taken out
- **WHEN** an `EXDATE` is a whole day
- **THEN** it removes the occurrence of an all-day event

#### Scenario: An override replaces
- **WHEN** an occurrence is overridden
- **THEN** the override replaces it, under the same occurrence name

#### Scenario: A cancelled override
- **WHEN** an override is cancelled
- **THEN** its occurrence is taken off

#### Scenario: Another event's override
- **WHEN** an override of another event has the same UID
- **THEN** it does not touch this one

#### Scenario: An orphan override
- **WHEN** an override's occurrence is not given by the rule
- **THEN** it stays as an event of its own

#### Scenario: An override in another zone
- **WHEN** an override is in UTC and its occurrence in a named zone
- **THEN** it finds its occurrence

### Requirement: Times in the user's zone
Converting events to drafts SHALL put a UTC time and a time in a named zone into the user's zone, local day and minute,
and keep a floating time as written. A zone name the system does not know SHALL be read as floating and counted. A
`DURATION` SHALL give the end when there is no `DTEND`, an end at midnight SHALL be the end of the day before, an all-day
event SHALL end on the day before its exclusive `DTEND` and with no end SHALL be one day. A cancelled event SHALL be left
out, and a timed event with no end or duration SHALL be left out and counted.

#### Scenario: UTC becomes local
- **WHEN** a time is in UTC
- **THEN** it becomes the local day and minute

#### Scenario: A named zone
- **WHEN** a time is in a named zone
- **THEN** it is moved to the user's zone

#### Scenario: A floating time
- **WHEN** a time is floating
- **THEN** it is kept as written

#### Scenario: An unknown zone
- **WHEN** a zone name is not known
- **THEN** it is read as floating and counted

#### Scenario: A duration gives the end
- **WHEN** an event has a `DURATION` and no `DTEND`
- **THEN** the duration gives the end

#### Scenario: An end at midnight
- **WHEN** an event ends at midnight
- **THEN** it ends at the end of the day before

#### Scenario: An exclusive all-day end
- **WHEN** an all-day event has a `DTEND`
- **THEN** it ends on the day before it

#### Scenario: An all-day event with no end
- **WHEN** an all-day event has no end
- **THEN** it is one day

#### Scenario: A cancelled event is left out
- **WHEN** an event is cancelled
- **THEN** it is left out

#### Scenario: No length
- **WHEN** a timed event has no end or duration
- **THEN** it is left out and counted

### Requirement: Repeats in the user's zone
An override of one occurrence SHALL keep its `RECURRENCE-ID` as the occurrence, and a repeating event SHALL give a draft
for each occurrence named by its start. Each occurrence SHALL be placed in the user's zone on its own day, so a summer time
change moves the local hour. A repeating event whose rule is not understood SHALL give its first occurrence and be counted,
a date taken out SHALL not be imported, and occurrences after the range SHALL not be made.

#### Scenario: An override keeps its occurrence
- **WHEN** an override is converted
- **THEN** its `RECURRENCE-ID` is the occurrence

#### Scenario: A repeat is expanded
- **WHEN** a repeating event is converted
- **THEN** a draft is made for each occurrence, named by its start

#### Scenario: Following summer time
- **WHEN** occurrences cross a summer time change
- **THEN** each is placed in the user's zone on its own day

#### Scenario: Summer time moves the hour
- **WHEN** summer time changes
- **THEN** the local hour moves

#### Scenario: An unreadable repeat is counted
- **WHEN** a repeating event's rule is not understood
- **THEN** it gives its first occurrence and is counted

#### Scenario: An exception is not imported
- **WHEN** a date is taken out of a repeating event
- **THEN** it is not imported

#### Scenario: The range ends the expansion
- **WHEN** occurrences fall after the range
- **THEN** they are not made

### Requirement: Importing events
Importing SHALL write each event in the range, with ascending counters, and leave out events outside the range or that make
no stretch. An event that spans into the range SHALL be imported, and a blank title SHALL be imported as Untitled event.
A context that does not exist SHALL be refused. Importing the same file again SHALL write nothing, and a changed event
SHALL write one event.

#### Scenario: Each event is written
- **WHEN** events in the range are imported
- **THEN** each is written, with ascending counters

#### Scenario: Filtered by date
- **WHEN** events fall outside the range or make no stretch
- **THEN** they are left out

#### Scenario: A spanning event
- **WHEN** an event spans into the range
- **THEN** it is imported

#### Scenario: Importing again
- **WHEN** the same file is imported again
- **THEN** nothing is written, and a changed event writes one event

#### Scenario: A blank title
- **WHEN** an event has a blank title
- **THEN** it is imported as Untitled event

#### Scenario: A missing context
- **WHEN** the context does not exist
- **THEN** the import is refused

### Requirement: Events the source no longer has
An event the source no longer has SHALL be offered for removal and not removed, and another calendar's events SHALL never
be offered. Removing the events confirmed SHALL write a removal for each one that exists.

#### Scenario: Gone events are offered
- **WHEN** the source no longer has an event
- **THEN** it is offered for removal, not removed

#### Scenario: Other calendars
- **WHEN** a calendar is imported
- **THEN** another calendar's events are never offered for removal

#### Scenario: Removing confirmed events
- **WHEN** the events confirmed are removed
- **THEN** a removal is written for each one that exists

### Requirement: Imported events in replay
An imported event SHALL be listed on its day, earliest first, with all-day events before timed ones, and one of several days
SHALL be listed on each. Its identity SHALL be calendar, UID and occurrence, so importing it again changes it, and the
same UID in another calendar, or another occurrence, is another event. An event SHALL be listed only in the context it was
imported into. Removing it SHALL take it off its day, removing it twice changing nothing more, and deleting the context
SHALL take its imported events with it. An event whose times make no stretch, or that names a missing context, SHALL be
ignored and counted. Replaying in any order SHALL give the same events, and a compaction SHALL carry them over.

#### Scenario: Listed on its day
- **WHEN** a day has imported events
- **THEN** they are earliest first, with all-day events before timed ones

#### Scenario: Importing again changes it
- **WHEN** the same event is imported again
- **THEN** it is changed instead of another being added

#### Scenario: Identity
- **WHEN** the same UID is in another calendar, or is another occurrence
- **THEN** it is another event

#### Scenario: Several days
- **WHEN** an event spans several days
- **THEN** it is listed on each of them

#### Scenario: Contexts are separate
- **WHEN** an event is imported into a context
- **THEN** it is listed only there

#### Scenario: Removing
- **WHEN** an event is removed
- **THEN** it comes off its day, and removing it twice changes nothing more

#### Scenario: Deleting the context
- **WHEN** the context is deleted
- **THEN** its imported events go with it

#### Scenario: Invalid events
- **WHEN** an event's times make no stretch or it names a missing context
- **THEN** it is ignored and counted

#### Scenario: Arrival order
- **WHEN** events are replayed in any order
- **THEN** the same events result

#### Scenario: Kept in a compaction
- **WHEN** the log is compacted
- **THEN** imported events are carried over

### Requirement: An import session
An import SHALL start today and end at the last day the file holds, within the furthest day the settings allow, and the
furthest day SHALL follow the setting and be set from the library. A day chosen beyond the furthest day, or before the
file's first, SHALL be held to them. Importing SHALL write the events of the range in the user's time zone on the current
context, and importing the same file again SHALL write nothing. What could not be read properly SHALL be counted, and a
file with no event SHALL begin nothing.

#### Scenario: The default range
- **WHEN** an import begins
- **THEN** the range starts today and ends at the last day the file holds, within the furthest day allowed

#### Scenario: The furthest day follows the setting
- **WHEN** the setting changes
- **THEN** the furthest day follows it

#### Scenario: Chosen days are clamped
- **WHEN** a day beyond the furthest day or before the file's first is chosen
- **THEN** it is held to them

#### Scenario: Importing writes events
- **WHEN** a file is imported
- **THEN** the events of the range are written, in the user's time zone, on the current context

#### Scenario: Importing twice
- **WHEN** the same file is imported again
- **THEN** nothing is written

#### Scenario: Counting what was guessed
- **WHEN** something could not be read properly
- **THEN** it is counted

#### Scenario: An empty file
- **WHEN** a file has no event
- **THEN** nothing begins

#### Scenario: Setting the furthest day
- **WHEN** the furthest day is set from the library
- **THEN** the session uses it

### Requirement: Repeats in an import
A repeating event SHALL be imported on every day its rule gives, up to the last day chosen, and an endless one SHALL make the
range reach the furthest day allowed. A date taken out of a repeating event since the last import SHALL be offered for
removal, and an override SHALL change its occurrence in place instead of adding another event.

#### Scenario: A repeat fills the range
- **WHEN** a repeating event is imported
- **THEN** it is on every day its rule gives, up to the last day chosen

#### Scenario: An endless repeat
- **WHEN** an endless repeating event is imported
- **THEN** the range reaches the furthest day allowed

#### Scenario: A removed occurrence
- **WHEN** a date has been taken out of a repeat since the last import
- **THEN** it is offered for removal

#### Scenario: An override in place
- **WHEN** an override changes an occurrence
- **THEN** the occurrence changes in place, with no second event

### Requirement: Offering removal in an import
An event the file no longer has SHALL be offered for removal and stay until it is confirmed, and events of a day outside the
range chosen SHALL not be offered.

#### Scenario: Missing events are offered
- **WHEN** the file no longer has an event
- **THEN** it is offered for removal, and stays until confirmed

#### Scenario: Only inside the range
- **WHEN** events fall on a day outside the range chosen
- **THEN** they are not offered for removal

### Requirement: Imported events in the window
The day shown SHALL list the imported events, timed ones laid out and whole-day ones apart, and a span drawn over an event
SHALL not be free, so no task is begun there.

#### Scenario: The day lists events
- **WHEN** a day is shown
- **THEN** it lists the imported events, timed ones laid out and whole-day ones apart

#### Scenario: Drawing over an event
- **WHEN** a span is drawn over an event
- **THEN** it is refused

#### Scenario: Events on their days
- **WHEN** a file is imported
- **THEN** its events appear on the days they fall on, and a task planned for the day goes round them

#### Scenario: A repeat in the window
- **WHEN** a repeating event is imported
- **THEN** it shows on each of its days, less the one taken out, and the one moved shows where it went

#### Scenario: Chosen days only
- **WHEN** days are chosen
- **THEN** nothing outside them is imported

#### Scenario: Removal is offered again
- **WHEN** the file is imported again after the source dropped an event
- **THEN** it offers to remove it, and a relaunch keeps the rest
