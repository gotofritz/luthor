# cards Specification

## Purpose

A card shows one task or project and edits it where it is clicked, each change kept at once. This spec holds what
renaming, notes, a project's kind and the project pulldown do, and what a completed item's card allows. The fields a
card shows for dates, repeat, tags and entries are in their own specs. The user-facing description is in
`docs/user-guide.md`, "Cards".

## Requirements

### Requirement: Renaming
Renaming an open task or project SHALL write one event with the title trimmed, refuse a blank title, and write nothing
for the title it has. The new title SHALL show in the list, the project and on the card. A task that is not open SHALL
refuse a rename by command.

#### Scenario: Renamed
- **WHEN** a task is renamed to " write report "
- **THEN** one event is written and the task is titled "write report"

#### Scenario: A blank title
- **WHEN** a task is renamed to a blank text
- **THEN** the rename is refused

#### Scenario: The same title
- **WHEN** a task is renamed to the title it has
- **THEN** nothing is written

#### Scenario: Shown in its project
- **WHEN** a task filed in a project is renamed
- **THEN** its project lists it under the new title

### Requirement: Notes as bullets
Notes SHALL be a list of bullet points, one for each non-blank line, trimmed, written back one to a line. Adding a
note SHALL add a bullet after the others (the first becomes the notes), text of several lines SHALL add one for each,
and a blank note SHALL write nothing. Deleting a bullet SHALL keep the others, deleting the only one SHALL clear the
notes, and deleting one that is not there SHALL write nothing. Notes SHALL follow the item into a project, a
completion, a reopening and another context, and a project's notes SHALL be bullets too.

#### Scenario: Lines are bullets
- **WHEN** notes hold three lines, one of them blank
- **THEN** there are two bullets, trimmed

#### Scenario: A note is added
- **WHEN** a note is added to an item that has notes
- **THEN** it follows them as a new bullet

#### Scenario: A first note
- **WHEN** a note is added to an item with none
- **THEN** it becomes the item's notes

#### Scenario: A blank note
- **WHEN** a blank note is added
- **THEN** nothing is written

#### Scenario: A bullet is deleted
- **WHEN** one of several bullets is deleted
- **THEN** the others are kept

#### Scenario: The only bullet is deleted
- **WHEN** the only bullet is deleted
- **THEN** the notes are cleared

#### Scenario: Notes follow the item
- **WHEN** a task with notes is filed in a project, completed and reopened
- **THEN** it still has its notes

### Requirement: Links in notes
Web addresses in notes SHALL be found as links: `http://`, `https://` and `www.` (which becomes `https://`), in any
case, with punctuation, brackets and quotes around an address left out and a bracket that belongs to it kept. Nothing
else SHALL become a link: not `javascript:`, `file:`, `mailto:` or another scheme, an email address, or a scheme or
`www.` with nothing after it.

#### Scenario: A full address
- **WHEN** a note holds "see https://example.com/a"
- **THEN** the address is a link

#### Scenario: A bare address
- **WHEN** a note holds an address starting with www.
- **THEN** it is a link to the same address with https

#### Scenario: Other schemes
- **WHEN** a note holds a javascript:, file: or mailto: address
- **THEN** none of them is a link

#### Scenario: Punctuation after an address
- **WHEN** an address is followed by a full stop or a comma
- **THEN** the punctuation is not part of the link

### Requirement: A project's kind
A project SHALL be parallel or sequential, changing the kind SHALL write one event, and setting the kind it has SHALL
write nothing. A sequential project SHALL hold back all but its first open task, and back to parallel SHALL offer them
all again. A project's own estimate SHALL be shown, and failing that the sum of its open tasks'.

#### Scenario: Made sequential
- **WHEN** a parallel project is made sequential
- **THEN** all but its first task are held back

#### Scenario: Back to parallel
- **WHEN** a sequential project is made parallel
- **THEN** all its tasks are offered again

#### Scenario: Surviving a relaunch
- **WHEN** a project is made sequential and the app is relaunched
- **THEN** only its first task is a next action

### Requirement: The project pulldown
The card of an open item SHALL have a pulldown listing every project under its parent, with its depth, leaving out the
item and everything inside it, so a project cannot be put under itself. Picking a project SHALL file the task there,
and picking no project SHALL take it out of its project.

#### Scenario: The tree
- **WHEN** the pulldown is opened
- **THEN** every project is listed under its parent, with its depth

#### Scenario: Not under itself
- **WHEN** the pulldown of a project is opened
- **THEN** it leaves out the project and everything inside it

#### Scenario: Filing from the card
- **WHEN** another project is picked
- **THEN** the task moves there

#### Scenario: No project
- **WHEN** No project is picked
- **THEN** the task is out of its project

### Requirement: A completed item's card
The card of a completed task or project SHALL show its facts read-only, with Reopen on it. Replay SHALL still apply a
rename, a note, a priority, an estimate, a tag and a due date to a completed item, but a dropped item SHALL ignore
edits, and a project completed SHALL keep its kind.

#### Scenario: Read-only
- **WHEN** a completed task is selected
- **THEN** its card cannot be edited

#### Scenario: Edits still apply
- **WHEN** a completed task is renamed and given a note
- **THEN** it takes the new title and the note

#### Scenario: A dropped item
- **WHEN** a dropped item is edited
- **THEN** the edit is ignored

### Requirement: The day it was created
A task or project SHALL remember the day it was created, and its card SHALL show it. What was created before the app
kept the day SHALL show none.

#### Scenario: Created today
- **WHEN** a task is captured today
- **THEN** its card shows today as the day it was created

### Requirement: The estimate sits under the entries
On the card of an open task the estimate SHALL be shown directly below the Entries list, or below its heading when the list is
empty, and labelled to say that it is the length each block of the task starts with, not the length of the whole task. The
card of a project SHALL keep its estimate where it is, since a project's estimate is its own or the sum of its tasks'.

#### Scenario: Below the entries
- **WHEN** the card of an open task with entries is shown
- **THEN** the estimate is directly below the Entries list

#### Scenario: Below the heading
- **WHEN** the card of an open task with no entries is shown
- **THEN** the estimate is directly below the Entries heading

#### Scenario: What it says
- **WHEN** the estimate of a task is shown
- **THEN** its label says that it is the length of each block

#### Scenario: A project
- **WHEN** the card of a project is shown
- **THEN** its estimate is where it was, and says nothing about blocks

### Requirement: Task Done on the card
The card of an open task SHALL offer a Task Done button, which does what ticking the task in a list does: it completes the
task, and for a task with a repeat rule it finishes the occurrence and leaves the task open, the button then being called Done
This Time. The card of a completed or dropped task SHALL not offer it. The card of a task SHALL not have an Add Tasks button;
Add Tasks stays in the context menu of a task.

#### Scenario: Done from the card
- **WHEN** Task Done is chosen on the card of an open task with no repeat rule
- **THEN** the task is completed on that day

#### Scenario: A repeating task
- **WHEN** the card of a task with a repeat rule is shown, and its button is chosen
- **THEN** the button is called Done This Time, the occurrence is finished and the task stays open

#### Scenario: A completed task
- **WHEN** the card of a completed task is shown
- **THEN** it offers no Task Done button
