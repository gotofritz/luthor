# text-export-import Specification

## Purpose

File → Export to Text… saves the library as one YAML file and File → Import from Text… adds what a file holds and the
library lacks. The export is a copy of what exists, not of how it came about; it is also what Compact Log rebuilds a log
from. This spec holds what the text carries, how it is read and which files are refused. The user-facing description is
in `docs/guide.md`, "Export and import as text".

## Requirements

### Requirement: What an export carries
An export SHALL name its format version and carry contexts, tags, tasks and projects: for each item its title, notes,
priority, estimate, kind, parent, the day created, whether it is open, completed or dropped, and its planned day, due date
with its time of day, start date, repeat, delegation and tags, with a task's mode and entries. Settings and the weekly
project review SHALL be carried. An item finished on its own SHALL stay so and one a project took along SHALL be listed with
that project. A project turned back into a task SHALL stay a task, a renamed default context SHALL keep its name, and a
finished task left behind in another context SHALL be exported without that parent.

#### Scenario: The format is named
- **WHEN** the library is exported
- **THEN** the text names its format version

#### Scenario: Fields are carried
- **WHEN** an item has a priority, estimate, kind or day created
- **THEN** they are carried

#### Scenario: A due time
- **WHEN** a due date has a time of day
- **THEN** it is carried, so compacting the log does not lose it

#### Scenario: A start date
- **WHEN** a task has a start date
- **THEN** it is carried, so compacting the log does not lose it

#### Scenario: Settings and reviews
- **WHEN** the library has settings and a weekly project review
- **THEN** they are carried

#### Scenario: Finished items
- **WHEN** an item was finished on its own, or a project took it along
- **THEN** the first stays so and the second is listed with that project

#### Scenario: A demoted project
- **WHEN** a project is turned back into a task once its tasks were done
- **THEN** it is still a task after a round trip

#### Scenario: A renamed default context
- **WHEN** the default context is renamed
- **THEN** it keeps its name

#### Scenario: A task left behind
- **WHEN** a task finished in a context its project later left is exported
- **THEN** it is exported without that parent

#### Scenario: An unknown context
- **WHEN** an item is in a context the export does not list
- **THEN** it is an error

### Requirement: Importing an export
Importing SHALL add the contexts, tags and items of a file that the library does not have yet, with the same IDs, so a round
trip through an empty library gives the same export. Importing what the library already has SHALL add no events, importing
the same file twice SHALL change nothing, and importing SHALL continue the Lamport counter of the log.

#### Scenario: A round trip
- **WHEN** an export is imported into an empty library
- **THEN** the library exports the same

#### Scenario: Importing twice
- **WHEN** what the library already has is imported
- **THEN** no events are added

#### Scenario: The counter continues
- **WHEN** an import is written
- **THEN** it continues the Lamport counter of the log

#### Scenario: Text carries the tasks
- **WHEN** the text is imported into an empty library
- **THEN** the same tasks and projects are there

#### Scenario: The same text twice
- **WHEN** the same text is imported twice
- **THEN** nothing is added the second time

#### Scenario: A file
- **WHEN** a file is imported
- **THEN** it is imported like its text

### Requirement: Telling libraries apart
Two libraries that differ SHALL say where, naming the first item by the start of its ID and counting the others. A
difference SHALL never show what an item says.

#### Scenario: Differences are named
- **WHEN** two libraries differ
- **THEN** the difference says where

#### Scenario: No text in a difference
- **WHEN** a difference names an item
- **THEN** it uses the start of its ID and never shows what it says

#### Scenario: Several differences
- **WHEN** several items differ
- **THEN** the first is named and the others are counted

### Requirement: The text as YAML
The text SHALL read back to what was written, titles that look like other YAML values SHALL stay text, and ampersands and
asterisks inside a title SHALL be text, not an alias.

#### Scenario: Reading gives back what was written
- **WHEN** the text is read
- **THEN** it gives back what was written

#### Scenario: Awkward titles
- **WHEN** a title looks like another YAML value
- **THEN** it stays text

#### Scenario: Ampersands and asterisks
- **WHEN** a title has an ampersand or an asterisk inside
- **THEN** it is text, not an alias

### Requirement: Files that are refused
A newer format version SHALL be refused, not guessed at, and so SHALL text that is not an export. A file or text over the
size limit SHALL be refused, the file before it is read, and a small file SHALL be read as it is. An alias SHALL be refused,
nested aliases that would grow without end quickly, and text nested far deeper than an export ever is SHALL be refused
without crashing. A title over the limit, or notes over theirs, SHALL be refused and a title at the limit read. Nothing SHALL
change when a file is refused.

#### Scenario: A newer format
- **WHEN** the format version is newer
- **THEN** it is refused, not guessed at

#### Scenario: Not an export
- **WHEN** the text is not an export
- **THEN** it is refused

#### Scenario: An alias
- **WHEN** the text uses an alias
- **THEN** it is refused

#### Scenario: Nested aliases
- **WHEN** nested aliases would grow without end
- **THEN** they are refused, quickly

#### Scenario: Text over the limit
- **WHEN** the text is over the size limit
- **THEN** it is refused

#### Scenario: A file over the limit
- **WHEN** a file is over the size limit
- **THEN** it is refused before it is read

#### Scenario: A small file
- **WHEN** a small file is read
- **THEN** it is read as it is

#### Scenario: A long title
- **WHEN** a title is too long
- **THEN** it is refused

#### Scenario: A title at the limit
- **WHEN** a title is at the limit
- **THEN** it is read

#### Scenario: Long notes
- **WHEN** notes are too long
- **THEN** they are refused

#### Scenario: Deep nesting
- **WHEN** the text is nested far deeper than an export ever is
- **THEN** it is refused without crashing

### Requirement: Export and import in the window
Text that is not an export SHALL leave the log alone and show an error, as SHALL a file over the size limit. An unreadable
log SHALL not be exported.

#### Scenario: Bad text
- **WHEN** text that is not an export is imported
- **THEN** the log is left alone and an error shows

#### Scenario: A big file
- **WHEN** a file over the size limit is imported
- **THEN** the log is left alone and an error shows

#### Scenario: An unreadable log
- **WHEN** the log is unreadable
- **THEN** it cannot be exported
