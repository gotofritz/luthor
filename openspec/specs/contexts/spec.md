# contexts Specification

## Purpose

A context is a separate set of tasks, projects and tags, such as Work or Private. The window shows one at a time and
nothing leaks from one into another. This spec holds how contexts are made, named, kept apart, moved between and
deleted. The user-facing description is in `docs/user-guide.md`, "Contexts".

## Requirements

### Requirement: Creating and renaming a context
Creating a context SHALL write `ContextCreated` with the trimmed name, and renaming one SHALL write `ContextRenamed`. A
blank name, or a name another context has, ignoring case, SHALL be refused; renaming a context to its own name in
another case SHALL be allowed. An unknown context SHALL not be renamed.

#### Scenario: Created
- **WHEN** a context is created
- **THEN** `ContextCreated` is written with the trimmed name

#### Scenario: A blank name
- **WHEN** a context is created with a blank name
- **THEN** it is refused

#### Scenario: A name already taken
- **WHEN** a context is created with a name another context has, in any case
- **THEN** it is refused

#### Scenario: Renamed
- **WHEN** a context is renamed
- **THEN** `ContextRenamed` is written

#### Scenario: Renamed to its own name
- **WHEN** a context is renamed to its own name in another case
- **THEN** it is allowed

#### Scenario: Invalid renames
- **WHEN** an unknown context is renamed, or one is renamed to another context's name
- **THEN** it is refused

### Requirement: The window's contexts
The context switcher SHALL list every context with the default one first, and a context made SHALL be listed and shown.
The lists SHALL show only the context shown; a remembered context that no longer exists SHALL fall back to the default
context. Switching SHALL show the context's inbox with nothing selected, and tasks and projects created SHALL belong to
the context shown. A blank or taken name SHALL create or rename nothing.

#### Scenario: Contexts are listed
- **WHEN** the switcher is opened
- **THEN** every context is listed, the default one first

#### Scenario: Only that context
- **WHEN** a context is shown
- **THEN** the lists show only its tasks and projects

#### Scenario: A context that is gone
- **WHEN** the remembered context no longer exists
- **THEN** the default context is shown

#### Scenario: Switching
- **WHEN** another context is picked
- **THEN** its inbox is shown with nothing selected

#### Scenario: Captured into the context shown
- **WHEN** a task or project is created in a context
- **THEN** it belongs to that context

#### Scenario: A new context is shown
- **WHEN** a context is created from the window
- **THEN** it is listed and shown

#### Scenario: An invalid name from the window
- **WHEN** a blank or taken name is given for a new context
- **THEN** nothing is created

#### Scenario: A context renamed in the window
- **WHEN** a context is renamed
- **THEN** it is listed under the new name

### Requirement: Contexts in replay
Replay SHALL create the default context, list created contexts after it in creation order, ignore creating one again
under the same ID, and keep a renamed context's place. A rename of an unknown context SHALL change nothing. A context
SHALL be found by its name ignoring case. Events with no context SHALL belong to the default context.

#### Scenario: The default context
- **WHEN** a log is replayed
- **THEN** the default context exists

#### Scenario: Creation order
- **WHEN** contexts were created
- **THEN** they are listed after the default context, in creation order

#### Scenario: Created again
- **WHEN** a context is created again under the same ID
- **THEN** nothing changes

#### Scenario: Renaming keeps the place
- **WHEN** a context is renamed
- **THEN** it keeps its place in the list

#### Scenario: Renaming an unknown context
- **WHEN** an unknown context is renamed
- **THEN** nothing changes

#### Scenario: Found by name
- **WHEN** a context is looked up by name
- **THEN** it is found ignoring case

#### Scenario: An old log
- **WHEN** events carry no context
- **THEN** their tasks and projects belong to the default context, and show there

### Requirement: Contexts stay apart
Nothing of one context SHALL show in another, in the state or in the window, and an unknown context SHALL be empty. A
task SHALL not be filed into a project of another context.

#### Scenario: Nothing leaks
- **WHEN** a task or project is in Work
- **THEN** it is not in the default context, and nothing of the default context is in Work

#### Scenario: An unknown context
- **WHEN** an unknown context is looked at
- **THEN** it is empty

#### Scenario: Capture into a context
- **WHEN** a task is captured or a project created in a context
- **THEN** the event carries that context, and an unknown context is refused

#### Scenario: Captured into a project
- **WHEN** a task is captured into a project
- **THEN** it takes the project's context

#### Scenario: Filing across contexts
- **WHEN** a task is filed into a project of another context
- **THEN** it is refused, and replay leaves a filing that got into the log where it was

#### Scenario: Contexts apart through a relaunch
- **WHEN** tasks are captured in two contexts and the app is relaunched
- **THEN** nothing leaks between them

### Requirement: Moving to another context
Moving a task or project to another context SHALL write `TaskMovedToContext`, and moving it into the context it is in
SHALL write nothing. An unknown context, or an item not open, SHALL be refused. A moved task SHALL leave its project and
land in the other context's inbox, and a moved project SHALL take its open tasks.

#### Scenario: A task moved
- **WHEN** a task is moved to Work
- **THEN** `TaskMovedToContext` is written

#### Scenario: A project moved
- **WHEN** a project is moved to the default context
- **THEN** `TaskMovedToContext` is written

#### Scenario: Moved where it is
- **WHEN** an item is moved into the context it is in
- **THEN** nothing is written

#### Scenario: An invalid move
- **WHEN** an item is moved to an unknown context, or is not open
- **THEN** it is refused

#### Scenario: A task arrives in the inbox
- **WHEN** a task is moved
- **THEN** it leaves its project and lands in the other context's inbox

#### Scenario: A project takes its tasks
- **WHEN** a project is moved
- **THEN** its open tasks go with it

#### Scenario: Moved to an unknown context
- **WHEN** a replayed move names an unknown context
- **THEN** nothing changes

#### Scenario: Only a move crosses over
- **WHEN** a task is filed into a project of another context, and then moved to that context
- **THEN** the filing is refused, and the move takes it across

#### Scenario: A moved task leaves the list
- **WHEN** a task is moved in the window
- **THEN** it leaves the list and shows in the other context's inbox

#### Scenario: The next task is selected
- **WHEN** the selected task is moved
- **THEN** the one that takes its place is selected

#### Scenario: Undoing a move
- **WHEN** a move is undone
- **THEN** the task is back in the list and in its project, and redo takes it across again

#### Scenario: A moved project leaves the sidebar
- **WHEN** a project is moved away
- **THEN** it leaves the sidebar, and the inbox is shown if the project was

### Requirement: Deleting a context
Deleting a context SHALL write `ContextDeleted`, and the context SHALL leave the list with its tasks, projects, tags,
blocks, reviews and settings, the others staying. An unknown context SHALL be refused or ignored and the only context
left SHALL stay. The built-in context MAY be deleted once another is left, and the first context left SHALL then be the
default. The state SHALL equal one that never had the context, whatever the arrival order, and a task captured in it
afterwards SHALL be ignored.

#### Scenario: Deleted
- **WHEN** a context is deleted
- **THEN** `ContextDeleted` is written

#### Scenario: Deleting an unknown context
- **WHEN** an unknown context is deleted
- **THEN** it is refused, and replay changes nothing

#### Scenario: The last context
- **WHEN** the only context left is deleted
- **THEN** it is refused, and replay keeps it

#### Scenario: The built-in context
- **WHEN** the built-in context is deleted with another left
- **THEN** it goes and the first one left is the default

#### Scenario: The default context chosen
- **WHEN** the default context chosen in settings is deleted
- **THEN** the first one left is the default

#### Scenario: The context is gone
- **WHEN** a context is deleted
- **THEN** it leaves the list and the others stay

#### Scenario: Its items are gone
- **WHEN** a context is deleted
- **THEN** its tasks and projects go, and the other contexts' stay

#### Scenario: Its tags, blocks and settings are gone
- **WHEN** a context is deleted
- **THEN** its tags, blocks and settings go

#### Scenario: As if it never was
- **WHEN** a context is deleted
- **THEN** the state equals one that never had it

#### Scenario: Order does not matter
- **WHEN** the events arrive in another order
- **THEN** the state is the same

#### Scenario: Written later by another Mac
- **WHEN** a task is captured in a deleted context afterwards
- **THEN** it is ignored

#### Scenario: Deleted through a relaunch
- **WHEN** Work is deleted and the app relaunched
- **THEN** everything in it is gone and the default context stays

### Requirement: Deleting the context shown
Deleting the context shown SHALL leave the list with its tasks and the window SHALL show the default context; deleting
another SHALL leave the window where it is. The settings view SHALL not be left on a context that is gone, and SHALL stay
open when the delete was done from it. A project and a task open in the context SHALL not stay selected, nothing that
reached into it SHALL be left to undo, and the last context SHALL not be deleted.

#### Scenario: The context shown is deleted
- **WHEN** the context shown is deleted
- **THEN** it leaves the list and the default context is shown

#### Scenario: Another is deleted
- **WHEN** another context is deleted
- **THEN** the window stays where it is

#### Scenario: Settings leave it
- **WHEN** a context is deleted while the settings view is on it
- **THEN** the settings view is on a context that exists

#### Scenario: Settings stay open
- **WHEN** a context is deleted from the settings view
- **THEN** the window stays in the settings, on the context now shown

#### Scenario: Selection cleared
- **WHEN** a context is deleted
- **THEN** a project and a task open in it are not left selected

#### Scenario: The last context in the window
- **WHEN** the only context is deleted
- **THEN** it cannot be

#### Scenario: Undo is cleared
- **WHEN** a context is deleted
- **THEN** there is nothing to undo that reached into it

### Requirement: Adding a context from the settings
A context added in the settings SHALL be listed and picked for editing, and the window SHALL stay in the settings on the
context it was in. A blank or taken name SHALL add nothing and keep the context picked.

#### Scenario: Added in the settings
- **WHEN** a context is added
- **THEN** it is listed and picked for editing, and the window stays in the settings

#### Scenario: An invalid name in the settings
- **WHEN** a blank or taken name is given
- **THEN** nothing is added and the context stays picked
