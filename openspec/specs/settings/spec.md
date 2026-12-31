# settings Specification

## Purpose

Settings are numbers and choices kept in the log as `SettingChanged` events: a global value every context falls back to,
and a value a context may override. This spec holds how a setting is changed, resolved and shown. The user-facing
description is in `docs/user-guide.md`, "Settings".

## Requirements

### Requirement: Changing a global setting
Changing a setting SHALL write one `SettingChanged` with no context, and clearing it SHALL write one with no value.
Giving a setting the value it has, or clearing one that is not set, SHALL write nothing.

#### Scenario: Changed
- **WHEN** a global setting is changed
- **THEN** one `SettingChanged` with no context is written

#### Scenario: Cleared
- **WHEN** a global setting is cleared
- **THEN** one `SettingChanged` without a value is written

#### Scenario: The same value
- **WHEN** a setting is given the value it has
- **THEN** nothing is written

#### Scenario: Clearing what is not set
- **WHEN** a setting that is not set is cleared
- **THEN** nothing is written

### Requirement: Overriding a setting for a context
Overriding a setting for a context SHALL write one `SettingChanged` carrying the context, and clearing the override SHALL
write one with no value. The same value, or an unknown context, SHALL write nothing or be refused. Replay SHALL ignore an
override for a context that is not active.

#### Scenario: Overridden
- **WHEN** a setting is overridden for a context
- **THEN** one `SettingChanged` carrying the context is written

#### Scenario: Override cleared
- **WHEN** an override is cleared
- **THEN** one `SettingChanged` without a value is written

#### Scenario: The same override
- **WHEN** an override is given the value it has
- **THEN** nothing is written

#### Scenario: An override for an unknown context
- **WHEN** a setting is overridden for a context that does not exist
- **THEN** it is refused, and replay ignores one that got into the log

### Requirement: Resolving a setting
A setting SHALL resolve to the context's override, else the global value, else the built-in default, the last value
winning. A value that fails to parse SHALL be ignored as an unknown one would be. An override SHALL be seen only by its
context.

#### Scenario: The built-in defaults
- **WHEN** nothing has been set
- **THEN** the built-in defaults apply

#### Scenario: The global value
- **WHEN** a global value is set
- **THEN** every context resolves to it

#### Scenario: The last value wins
- **WHEN** a setting is changed more than once
- **THEN** the last value wins

#### Scenario: Cleared falls back
- **WHEN** a global value is cleared
- **THEN** the built-in default applies

#### Scenario: A value that does not parse
- **WHEN** a value fails to parse
- **THEN** it is ignored

#### Scenario: An override
- **WHEN** a context overrides a setting
- **THEN** it resolves to the override and the others to the global value

#### Scenario: An override cleared
- **WHEN** an override is cleared
- **THEN** the context falls back to the global value

#### Scenario: The day start for one context
- **WHEN** the day start is overridden for a context
- **THEN** that context alone has it

#### Scenario: Global applies, a context overrides
- **WHEN** a global number is set and a context overrides it
- **THEN** it applies everywhere except in that context

### Requirement: The default context
The default context SHALL be the one chosen in settings, and the built-in one until another is chosen. Choosing one that
does not exist SHALL be refused, and one that no longer exists SHALL fall back to the built-in one.

#### Scenario: The built-in default context
- **WHEN** none is chosen
- **THEN** the default context is the built-in one

#### Scenario: Chosen
- **WHEN** a default context is chosen
- **THEN** one `SettingChanged` is written for it

#### Scenario: An unknown default context chosen
- **WHEN** a context that does not exist is chosen
- **THEN** it is refused

#### Scenario: A default context that is gone
- **WHEN** the chosen default context no longer exists
- **THEN** the built-in one is the default

### Requirement: The furthest calendar import
The furthest calendar import SHALL be 6 months until changed, SHALL use the global value, and SHALL ignore a value that
is not a whole number of months from 1 to 60.

#### Scenario: Six months
- **WHEN** it has not been changed
- **THEN** it is 6 months

#### Scenario: A global value
- **WHEN** it is set globally
- **THEN** that value is used

#### Scenario: A bad value
- **WHEN** the value is not a number of months from 1 to 60
- **THEN** it is ignored

### Requirement: The settings view
The settings view SHALL have no project path and no task selected. Changes made in it SHALL resolve in the window: global
settings to the new value, the day start through a dedicated action, and a context's settings to its override, marked
overridden, until cleared. Switching context SHALL show that context's own settings, and the library SHALL resolve to the
library-wide values.

#### Scenario: Showing the settings
- **WHEN** the settings are shown
- **THEN** there is no project path and no task selected

#### Scenario: A global change
- **WHEN** a global setting is changed in the window
- **THEN** the global settings resolve to it

#### Scenario: The day start
- **WHEN** the day start is changed
- **THEN** it changes through a dedicated action

#### Scenario: An override in the window
- **WHEN** the current context overrides a setting
- **THEN** it resolves to the override and is marked overridden

#### Scenario: Clearing in the window
- **WHEN** the override is cleared
- **THEN** the global value applies again

#### Scenario: Another context's settings
- **WHEN** the context is switched
- **THEN** its own settings are shown

#### Scenario: Library-wide settings
- **WHEN** a library-wide setting is changed
- **THEN** the library resolves to it

### Requirement: The accent
A context SHALL have an accent: the global one unless it picks its own. Changing a context's accent SHALL change it
alone, and clearing it SHALL follow the global accent again. The window SHALL be told when another context's accent
changes, or when the context shown has a setting overridden.

#### Scenario: The global accent
- **WHEN** the global accent is changed
- **THEN** a context without its own accent follows it

#### Scenario: A context's accent
- **WHEN** a context picks an accent
- **THEN** it resolves to it, and another context keeps the global accent

#### Scenario: The accent cleared
- **WHEN** a context's accent is cleared
- **THEN** it follows the global accent again

#### Scenario: The accent of the context shown
- **WHEN** a context's accent changes
- **THEN** the context shown keeps its own

#### Scenario: Another context's accent
- **WHEN** another context's accent changes
- **THEN** the window is told

#### Scenario: An override in the context shown
- **WHEN** the context shown has a setting overridden
- **THEN** the window is told

### Requirement: Editing a context's settings
A context's settings SHALL change for it alone, and the context shown SHALL see a change when it is the one changed.
The settings view SHALL open on the context picked without changing the context shown; with none picked, the context
shown SHALL be edited, and opening the settings the usual way SHALL edit it again.

#### Scenario: The day start of one context
- **WHEN** a context's day start is changed
- **THEN** it changes for that context alone

#### Scenario: The context shown sees it
- **WHEN** the context shown is the one changed
- **THEN** it sees the change

#### Scenario: Opening on a context
- **WHEN** the settings are opened on a context
- **THEN** they show it, and the context shown does not change

#### Scenario: No context picked
- **WHEN** none is picked
- **THEN** the context shown is edited

#### Scenario: Opened the usual way
- **WHEN** the settings are opened the usual way
- **THEN** the context shown is edited again
