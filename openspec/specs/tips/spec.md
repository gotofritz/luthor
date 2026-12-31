# tips Specification

## Purpose

The header shows one tip a day, a line of text picked at random from the tips never shown. Tips live in the log, so they
are the same on every Mac. This spec holds how tips are kept, picked, shown and edited. The user-facing description is
in `docs/user-guide.md`, "Tips".

## Requirements

### Requirement: The list of tips
A tip SHALL keep only its text and the day it was last shown. A library with no tip event SHALL hold the welcome tip,
which says that tips exist and where to change them; a tip written SHALL go after it, and the welcome tip SHALL stay until
removed. Tips SHALL be on to begin with and list in the order they were first written; writing one again SHALL change its
text only.

#### Scenario: The welcome tip
- **WHEN** no tip event has been written
- **THEN** the list holds the welcome tip, and none is shown until one is picked

#### Scenario: Tips are on
- **WHEN** nothing has been set
- **THEN** tips are on

#### Scenario: A tip written
- **WHEN** a tip is written
- **THEN** it goes after the welcome tip, which stays until it is removed

#### Scenario: Showing the welcome tip
- **WHEN** the welcome tip is shown
- **THEN** it stays in the list, with the day

#### Scenario: Order
- **WHEN** tips are listed
- **THEN** they are in the order they were first written, and writing one again changes its text only

#### Scenario: Never shown
- **WHEN** a tip has not been shown
- **THEN** it has no day

#### Scenario: Shown
- **WHEN** a tip is shown
- **THEN** the day is recorded, and a tip that does not exist is ignored

#### Scenario: Rewritten
- **WHEN** a tip is rewritten
- **THEN** it keeps the day it was shown

#### Scenario: Removed
- **WHEN** a tip is removed
- **THEN** it goes, and removing one that does not exist is ignored

#### Scenario: Arrival order
- **WHEN** the same tip events arrive in any order
- **THEN** they replay to the same tips

#### Scenario: Rewinding
- **WHEN** the days are rewound
- **THEN** every tip but the one kept loses its day

### Requirement: The tip of the day
The tip of a day SHALL be the one shown that day, and none before one is. It SHALL be none while tips are off, and none
on a day it was dismissed; a tip shown the next day SHALL show.

#### Scenario: The tip shown that day
- **WHEN** a tip was shown on a day
- **THEN** it is the tip of that day, and none is before one is shown

#### Scenario: Tips off
- **WHEN** tips are off
- **THEN** there is no tip

#### Scenario: Dismissed
- **WHEN** the day was dismissed
- **THEN** there is no tip that day, and a tip shown the next day shows

#### Scenario: Another order
- **WHEN** the setting events arrive in any order
- **THEN** the tip of the day is the same

### Requirement: Editing tips
Adding a tip SHALL write one `TipSet` with a new ID, and a blank tip SHALL be refused. Adding to the default list SHALL
keep the welcome tip in front. Editing SHALL write a `TipSet` for that tip; an unknown tip or a blank text SHALL be
refused. Removing SHALL write one `TipRemoved`, and an unknown tip SHALL be refused. Tips SHALL not be taken back with
Undo.

#### Scenario: Adding
- **WHEN** a tip is added
- **THEN** one `TipSet` with a new ID is written, and a blank tip is refused

#### Scenario: Adding keeps the welcome tip
- **WHEN** a tip is added to the default list
- **THEN** the welcome tip stays in front of it

#### Scenario: Editing
- **WHEN** a tip is edited
- **THEN** a `TipSet` for it is written, and an unknown tip or a blank text is refused

#### Scenario: Removing
- **WHEN** a tip is removed
- **THEN** one `TipRemoved` is written, and an unknown tip is refused

#### Scenario: Not undoable
- **WHEN** a tip is added, edited or removed
- **THEN** it cannot be taken back with Undo

#### Scenario: Kept in a compaction
- **WHEN** the log is exported as text
- **THEN** tips are not in it, so a compaction carries them over

### Requirement: Picking the tip
Showing SHALL pick at random among the tips never shown and write one `TipShown`, once. When every tip has been shown,
all but the last shown SHALL be rewound before the pick; a list of one tip SHALL show it again, and a pick out of range
SHALL be brought into it. Showing SHALL write nothing while tips are off, the list is empty or the day was dismissed.
Dismissing SHALL set the day and write nothing if it was already dismissed.

#### Scenario: Showing
- **WHEN** the tip is shown
- **THEN** it is picked among the tips never shown, and one `TipShown` is written, once

#### Scenario: The pick
- **WHEN** a pick is made
- **THEN** it is among the tips with no day, given how many there are

#### Scenario: All shown
- **WHEN** every tip has been shown
- **THEN** all but the last shown are rewound before the pick

#### Scenario: One tip
- **WHEN** the list has one tip
- **THEN** it is shown again

#### Scenario: A pick out of range
- **WHEN** a pick is outside the range
- **THEN** it is brought into it

#### Scenario: Nothing to show
- **WHEN** tips are off, the list is empty or the day was dismissed
- **THEN** showing writes nothing

#### Scenario: Dismissing
- **WHEN** the tip is dismissed
- **THEN** the day is set, and a day already dismissed writes nothing

### Requirement: Tips from text
Appending text SHALL add a tip for each non-blank line, trimmed, after the ones there, skipping a line a tip already has
and a line repeated in the text. Replacing SHALL remove the tips there first. Text with no line SHALL change nothing, even
when replacing, and lines ending in carriage returns SHALL be read as lines.

#### Scenario: Appending
- **WHEN** text is appended
- **THEN** a tip is added for each non-blank line, trimmed, after the ones there

#### Scenario: Duplicates skipped
- **WHEN** text is appended
- **THEN** a line a tip already has, and a line repeated in the text, are skipped

#### Scenario: Replacing
- **WHEN** text replaces the tips
- **THEN** the tips there are removed and the lines added

#### Scenario: No lines
- **WHEN** the text has no line
- **THEN** nothing changes, even when replacing

#### Scenario: Windows line ends
- **WHEN** lines end in carriage returns
- **THEN** they are read as lines

### Requirement: Tips in the log
Each tip event SHALL be one line of the log: `TipSet` with the tip and its text, `TipShown` with the day, `TipRemoved`
with the tip and `TipsRewound` with the tip kept.

#### Scenario: TipSet
- **WHEN** a tip is set
- **THEN** it is one line with the tip and its text

#### Scenario: TipShown
- **WHEN** a tip is shown
- **THEN** it is one line with the day

#### Scenario: TipRemoved
- **WHEN** a tip is removed
- **THEN** it is one line with the tip

#### Scenario: TipsRewound
- **WHEN** the days are rewound
- **THEN** it is one line with the tip kept

### Requirement: The tip in the window
The window SHALL show the welcome tip once the day's tip is picked in a library with no tips, write the day it was shown
once, and show the next tip the next day, the first again after the last. The pick SHALL be random among the tips never
shown. Clicking it SHALL hide it for the day on every Mac reading the log, without keeping it for Undo. Turning tips off
SHALL hide it and record nothing as shown.

#### Scenario: The welcome tip shows
- **WHEN** a library has no tips and the day's tip is picked
- **THEN** the welcome tip shows

#### Scenario: The day is written
- **WHEN** a tip is shown
- **THEN** the day it was shown is written, once

#### Scenario: The next day
- **WHEN** the next day comes
- **THEN** the next tip shows, and the first again after the last

#### Scenario: The last pick decides
- **WHEN** a tip is picked
- **THEN** the pick is random among the tips never shown

#### Scenario: Dismissed for the day
- **WHEN** the tip is clicked
- **THEN** it is hidden for the day, and not kept for Undo

#### Scenario: Dismissed on another Mac
- **WHEN** a tip is dismissed on one Mac
- **THEN** another Mac reading the same log hides it

#### Scenario: Turned off
- **WHEN** tips are turned off
- **THEN** the tip is hidden, and nothing is recorded as shown

#### Scenario: Editing in the window
- **WHEN** a tip is added, edited or removed
- **THEN** the list shows it added, its text changed or it gone

#### Scenario: A blank tip in the window
- **WHEN** a blank tip is added
- **THEN** it is not added

#### Scenario: Appending and replacing in the window
- **WHEN** tips are imported from text
- **THEN** appending keeps the tips and adds the lines, and replacing swaps them

### Requirement: Previewing a tip
Previewing a tip SHALL show it in the header, write nothing and leave the day's tip alone. Clicking a preview SHALL end it
without hiding the day's tip, and a second click SHALL hide that. A preview of a tip that is removed SHALL go.

#### Scenario: Previewing
- **WHEN** a tip is previewed
- **THEN** it shows in the header, nothing is written and the day's tip is left alone

#### Scenario: Clicking a preview
- **WHEN** a preview is clicked
- **THEN** it ends without hiding the day's tip, and a second click hides that

#### Scenario: A removed preview
- **WHEN** a tip being previewed is removed
- **THEN** the preview goes

### Requirement: Tips on every Mac
Tips written in Settings SHALL come one a day, none twice until all have come, and never the same two days running. The
welcome tip of a new Mac SHALL be dismissed for the day on every Mac that shares the log, and turning tips off SHALL hide
them until turned back on.

#### Scenario: The welcome tip dismissed everywhere
- **WHEN** the welcome tip is clicked on a new Mac
- **THEN** it is hidden for the day on both Macs

#### Scenario: One a day
- **WHEN** tips are written in Settings
- **THEN** they come one a day, none twice until all have come, never the same two days running

#### Scenario: Turning tips off
- **WHEN** tips are turned off
- **THEN** the tip is hidden until they are turned back on
