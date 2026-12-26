# AGENTS.md

## What This Is

Luthor is a personal task system built around the ALPEN daily-planning
method, with OmniFocus as a reference: a **local-first,
event-sourced** Swift app for Mac (iOS later) that syncs an append-only event
log through the Dropbox API. One user, built to last.

> Events are the source of truth, not the database.

Two words are easy to mix up. A **context** is a separate set of tasks,
projects and tags, such as Work or Private (the context switcher at the top of
the window). A **view** is a screen on the navigation rail: Inbox, Projects,
Prios, Today, Calendar, Reviews, Tags, Settings. Before 2026-12-08 these were
called "view" and "place" (see the event-sourcing rules for the log).

## Read First

- `README.md` — project overview
- `docs/plans/20261207_product_and_architecture.md` — product, ALPEN method, architecture choices
- `docs/guide.md` — user guide, describes shipped behaviour
- `docs/log-format.md` — the event log's files, line format and what may change
- `docs/event-reference.md` — what each event means: fields, replay behaviour, when it is ignored
- `docs/ui-reference.md` — numbered names for every part of the window, with annotated screenshots; use these labels when talking about the UI
- `docs/plans/*.md` — other active plans (iOS, deferred)
- `openspec/specs/` — what the app does and must keep doing, one folder for each area, each scenario covered by a
  test; `openspec/changes/` — what is proposed and not built yet; `openspec/changes/archive/` — every built change
- Open work is in GitHub issues. `docs/archive/` is history: do not load it
  unless a decision needs it

## Project Rules

- Use `gh` for GitHub operations when available; in environments without it
  (e.g. remote agent sessions), use the GitHub MCP tools instead
- Run commands from project root
- There is one user, on one Mac. Never cater for older builds: no version
  markers, no refusal or read-only guards for a log a newer build wrote, no
  compatibility shims so an old build can open or write a newer log. Do not
  ask whether to; the answer is no. (The frozen event format below is about
  the user's own old logs replaying, not about old builds)
- Strictly task execution. Notes and knowledge management live in Joplin;
  do not add note-taking features

## Plans

- Active: `docs/plans/`
- Archive: `docs/archive/`
- Plan filename format: `YYYYMMDD_name_of_plan.md`
  Example: `20261207_product_and_architecture.md`
- Archive completed plans in the same PR, with `git mv` and the same name.
  Update links from `docs/plans/<name>` to `docs/archive/<name>` in that PR

## Architecture

Layers, from the inside out:

```
Domain       pure Swift: events, entities, GTD rules, reducers
Store        append-only event log (canonical) + projections (in memory; SQLite/GRDB only once replay is slow)
Sync         transport adapter: Dropbox API now, CloudKit maybe later
UI           SwiftUI, Mac first, iOS later
```

Data flow:

```
user action → command → new event(s) → append to log → reduce → projection → UI
remote events → merge into log → deterministic replay → projection → UI
```

### Boundaries

| Concern | Lives in | Never in |
|---------|----------|----------|
| Event definitions | Domain | UI, Sync |
| GTD rules (defer, due, sequential projects, availability) | Domain, pure functions | views, SQL |
| State from events | reducers (pure, deterministic) | views, sync code |
| Fast queries | SQLite projections | — |
| Canonical data | event log | SQLite |
| Network, OAuth, file transfer | Sync adapter behind a protocol | Domain, UI |
| Layout, colour, spacing | SwiftUI views | Domain |

### Event-sourcing rules

- Events are append-only. Code never edits or deletes a written event
- The event format is frozen (since 2026-10-18). Events are a public,
  persisted format on every device: never rename a field or change its
  meaning; add a new event type or a new optional field instead. Old logs
  must always replay, checked by the golden log in
  `Tests/LuthorStoreTests/Fixtures/golden-log.jsonl`, which must also replay to
  `golden-state.yaml` (what it means, not just that it decodes). A PR that adds
  an event type adds a row to `EventTypeRegistry` (the one place a type is named), its case to `EventPayload`, `EventPayload.data` and `isBeyondExport` (switches with no default, so it does not build otherwise), a line to `Fixtures/frozen-event-types.txt` and its fields to `Fixtures/frozen-event-fields.txt` (a rename or removal of a type or a field fails a test) and lines to the golden log, and to the state file if they change it; the tests fail if a type has none. A new optional field of an existing type is added to `frozen-event-fields.txt` and to a golden line. The same PR writes or updates the event's entry in `docs/event-reference.md` (fields, which are optional, what replay does, when it is ignored)
- The format changed once, on 2026-12-08, when "view" became "context": the field `viewID` is
  now `contextID`, the events `ViewCreated`, `ViewRenamed` and `TaskMovedToView` are
  `ContextCreated`, `ContextRenamed` and `TaskMovedToContext`, and the YAML export is format 2
  (`contexts` and `context` keys). `scripts/migrate-view-to-context.sh` rewrites a log (it backs
  the file up first) and is thrown away once every Mac has run it
- A build skips an event type it does not know, or a known event with an enum
  value it does not know (a new priority, say), and leaves its line in the
  log, so an older build can open a newer log. An event that is broken in
  other ways is reported with its file and line number and left out of the
  state, not fatal; the app offers Repair Log, which moves this device's bad
  lines into `<file>.rejected` (never another device's file). Appends start on
  a fresh line if the file lacks a final newline, and are `fsync`ed (not
  `F_FULLFSYNC`; a power cut may still lose the last write on a drive that lies)
- A breaking change to the format (one that cannot be done additively) is
  allowed only with a one-off migration script that rewrites the log, a
  tested backup of the log before it runs, and a breaking (`!`) Conventional
  Commit, so the release version moves to the next major (minor while
  below 1.0) and says the log needs migrating. Note it in the PR body
- Each event carries a unique ID, the originating device ID and an ordering
  key, and may carry `at`, the time it was written (set by the injected
  `WallClock`; informational only, no reducer or ordering reads it). Replay of the same set of events in any arrival order produces the same
  state
- A task has no planned day of its own: it is on the days of its unticked entries and open blocks, worked out when read.
  `TaskScheduled` and `TaskUnscheduled` are no longer written by any command (`make architecture` checks) and replay ignores
  them for the plan, keeping only the day a finished task is remembered under for the daily review
- Reducers are pure: no I/O, no `Date()`, no `UUID()`, no randomness.
  Inject clocks and ID generators
- SQLite is disposable. Any projection must be rebuildable from the event log
  alone; a schema change is handled by dropping and rebuilding the projection,
  not by migrating it
- The domain never imports GRDB, SwiftUI or Dropbox SDK code
- Sync syncs event files, never the SQLite database

Update `docs/plans/20261207_product_and_architecture.md` (or a successor)
before merging changes affecting architecture, boundaries or core patterns.

### Code map

What is where today. Grep for anything finer; this only orients.

```
Package.swift                SwiftPM manifest: every module and test target
Sources/
  LuthorDomain/              pure Swift, imports nothing
    WallClock.swift          Timestamp (whole seconds since 1970) and the WallClock protocol: what time an event was written, told to commands, never read by a reducer
    Events.swift             event payloads + EventEnvelope (id, device, lamport, and `at`, the optional time written), replay order;
                             TaskCompleted carries the optional day done (`completedOn`), CompletionDated gives an older completion its day; TaskCaptured carries the optional day created (`createdOn`), parent and kind (a
                             project is an item with a kind); TaskMoved, TaskKindChanged;
                             Priority (A, B, C, someday), TaskPrioritized and TaskEstimated
    PlanningEvents.swift     TaskScheduled/Unscheduled (no longer written by a command, ignored by replay but for the review's record of the day), DayPlanOrdered, DayCapacitySet (no longer written or read),
                             TaskDelegated/Reclaimed, TaskDropped, TaskDueSet, TaskDeferUntilSet (a start date: the task is no candidate before it), DayHoursSet (no longer written or read),
                             TaskStartSet (the minute a planned task starts at; no longer written, `setStart` makes a block instead, and the first one a task is given clears this)
    EntryEvents.swift        TaskMode (standalone, steps or series), TaskEntry (text and optionally a tick, a day, a start time and minutes), TaskModeSet, EntrySet (adds an entry or changes the one with this ID, all of it; a new one goes at its `position` or last) and EntryRemoved: a task's list of entries, each with an ID of its own so two Macs adding at once both keep theirs
    LibraryState+Entries.swift  applying the three events (a task that does not exist or is dropped, blank text and negative minutes are set aside; a completed task keeps its entries), `mode(of:)` (a standalone task with a repeat rule reads as a series), `entries(of:)`, `isSeries`; the mode and entries live on TaskItem, so they go with a deleted task or one moved to another context
    Commands+Entries.swift   set a task's mode (another mode than series stops its rule), add, change, tick and remove an entry (a blank text and negative minutes are refused; nothing written when nothing changes)
    CalendarBlockEvents.swift  BlockSet (a stretch of a day, start and end, pointing at a task or at none: an untracked block with a title, and optionally at one entry of the task, the step or occurrence it is for; a task can have several blocks on a day and on several days; setting it again keeps its tick; `sizedByHand` says its length was set by hand, so the estimate does not resize it), BlockRemoved, BlockTicked (a ticked block is locked in its place)
    LibraryState+Blocks.swift  applying the block events, `blocks(in:on:)` (untracked), `blocks(of:on:)`/`blocks(of:)` (a task's), `block(_:)`; a block puts its task on its day, goes with a deleted task, a task taken to another context or a deleted context
    ICSParser.swift          ICSParser.parse: the events of an `.ics` file (UID, RECURRENCE-ID, start and end with their zone as written, DURATION,
                             all-day, SUMMARY, RRULE, EXDATE, repeat and cancelled marks), pure; no time zone is resolved; ICSEvent, ICSDateTime, ICSZone
    ICSRecurrenceRule.swift  ICSRecurrenceRule (an `RRULE`: daily, weekly, monthly, yearly with INTERVAL, COUNT, UNTIL, BYDAY, BYMONTHDAY, BYMONTH, BYSETPOS, WKST; `nil` for anything else) and its days from a start
    ICSRecurrence.swift      ICSRecurrence.expand: the events of a file with each repeating one replaced by its occurrences in a range (EXDATE dropped, an override standing in for its occurrence), no zone arithmetic; ICSExpansion
    CalendarMatchEvents.swift  CalendarEventMatched (an imported event, by the same identity, is for a task: matching again changes it) and CalendarEventUnmatched
    LibraryState+CalendarMatch.swift  applying the two match events (set aside for an event not held or a task that does not exist; the match goes with the event, the task or the context), `matchedTask(of:)`, `matchedTaskItem(of:)`, `matchedEvents(of:)`
    Commands+CalendarMatch.swift  `matchImportedEvent` and `unmatchImportedEvent` (nothing written when nothing changes)
    CalendarImportEvents.swift  CalendarEventImported (an event of a source calendar, placed on days in a context; identity is calendar ID + UID + occurrence, writing it again changes it) and CalendarEventRemoved
    DayEvent.swift           DayEvent (a timed imported event cut to one day) and `LibraryState.dayEvents(in:on:)`; the day's plan carries them (and `allDayEvents`), and its layout never moves them: tasks and blocks go round
    LibraryState+CalendarImport.swift  ImportedEventKey, ImportedEvent, applying the two events, `importedEvents(in:on:)` (a day's imported events, whole-day ones first), `importedEventKeys(ofCalendar:)`
    Commands+CalendarImport.swift  `importCalendar` (upserts the events in a range of days, writes only what changed, and returns the held events the source no longer has to offer for removal) and `removeImportedEvents`; ImportedEventDraft
    CalendarDate.swift       pure year-month-day type (weekday, adding days, ISO text); the domain
                             never reads a clock, callers pass today in
    ReviewEvents.swift       TaskTimeLogged, UnplannedTimeLogged, DayReviewed
    TagEvents.swift          TagCreated, TaskTagged, TaskUntagged, TagDeleted
    RepeatRule.swift         RepeatRule (every n days/weeks/months/years, weekdays, from due date or from completion) and
                             its pure nextDue(after:completedOn:today:)
    RepeatEvents.swift       TaskRepeatSet, TaskRecurred (next task copied from the previous one; its ID is
                             TaskID.recurring(after:), so two devices make the same one)
    ProjectReviewEvents.swift  ReviewInterval (off or every n days; n on the wire, 0 for off), ReviewDefaultSet,
                             ReviewIntervalSet, ReviewDateSet (a chosen next
                             review), TaskReviewed, ReviewDatesRestored (the last review day and the chosen next one put back, either
                             cleared: what undoing a review change writes)
    TipEvents.swift          TipSet, TipRemoved, TipShown, TipsRewound (a tip's text and the day it was last shown: all a tip keeps)
    Commands+Tips.swift      add, edit and remove a tip, import tips from text (one a line), record today's tip as shown, hide it for the day
    LibraryState+Tips.swift  TipItem, the tips (the welcome tip until a tip event changes the list), `tip(on:)`: the tip
                             picked for the day (`Commands.showTip` picks at random among those never shown, rewinding first when none is); hidden while tips are off or dismissed that day
    UnknownValue.swift       UnknownValueError: a closed enum in a known event holds a value this build does not know; the log reader skips such an event like an unknown type and leaves its line
    EventPayload+Data.swift  EventPayload.data: the payload struct of any event (what the log writes under `data`), a switch with no default
    Identifiers.swift        EventID, DeviceID, TaskID (one ID for tasks and projects; derived IDs for the next
                             of a repeat and for copies in a copied subtree), TagID, ContextID (+ ContextID.default), EntryID (+ derived IDs for the entries of a copy)
    Commands.swift           command → new events; IDGenerator protocol, CommandError; `after(_:lamport:)` binds
                             the held state, so a command is given only the events since and replays nothing
    Commands+PlanEntry.swift  the planned day as an entry: `putOnDay(of:to:from:)` is how every plan change is written, by giving an entry a date (the first free entry, else a dash; a dash is removed again, any other entry just loses its date), and `scheduleFromEntry` puts the task on the date of one of its entries and makes a block for it
    Commands+Planning.swift  schedule and `plan` (a someday task is promoted to no priority first, here and in `scheduleFromEntry` and `moveToDay`; an entry gets the date; the blocks of the day left go with it unless kept), unschedule and `removeFromDay` (take the entries and blocks of the day off), order, set a start (a block as long as the estimate), delegate, reclaim, drop, send to someday
    Commands+Completion.swift  `finish` (Task finished: completes the whole task, a series too, which `complete` only logs an occurrence of), reopen a completed or dropped task or project, and date the completions that have no day
    Commands+Contexts.swift  create, rename and delete a context (the only one left is refused)
    Commands+Blocks.swift    add an untracked block or a block of a task (a standalone task has one open block, a second is refused), change times (and an untracked block's title; a new length marks a task's block as sized by hand unless it is the estimate; a ticked block's ticked entry takes the new day, start and length), remove (the dash step or occurrence made for it goes too), tick (ticks or unticks the entry the block is for with it, never adds one), `addBlockToCompleted` (Add Another Block on a completed standalone task: multiple, its done block an entry, reopened, a new entry and block, one step)
    Commands+BlockSizing.swift  the blocks follow the card: `resizeBlocks` (the estimate sets a standalone task's one block; for a series or steps it resizes the open blocks from today on that were not sized by hand) and `moveToDay` (a task put on a new day takes its open blocks along)
    Commands+Due.swift       set or clear a task's due date (hard deadline or target date), its time of day (`TaskDueSet.minute`) or start date
    Commands+Repeat.swift    set or stop a task's repeat (a task in steps mode that is given one becomes a series), skip an occurrence, and the next project made by complete
    Commands+StepBlocks.swift  StepOutcome (Done for now, Finished), `LibraryState.defaultOutcome(ofBlock:)` (Finished for the last step not ticked) and `completeBlock` and `confirmBlock` (what the review does with an ended block): ticks a block and the step it is for with the block's times, and with Finished completes the task (a series too), which drops the steps not ticked (`dropOpenSteps`)
    Commands+Split.swift     `splitIntoSteps`: a task into steps mode with two steps and a block for each, no copy (a series is not split)
    Commands+NextEntry.swift  the next occurrence of a repeating task is an unticked dated entry with no block (`LibraryState.nextEntry(of:)`): made when the repeat is set, by `advanceOccurrence` when an occurrence is finished (the rule counted from the occurrence finished) and moved by `skipOccurrence`; the Deadline is separate and never follows it; `planForNextEntry` puts the task on that date and `clearRecurringDate` (taking the task off its day) leaves the entry with no date
    Commands+Series.swift    finishing an occurrence of a series (`complete` on one): an `EntrySet` (ticked, "Done", the day, the start and length of the task's block that day or else the time it was done), the due date moved on by the rule, the task's first block today not ticked, ticked, and the task planned for its next entry (for no day if it has no rule); the same `moveOn` for a skip, which takes the blocks off instead
    Commands+Tags.swift      create and delete a tag, tag and untag a task, tag by name (creating the tag), set a task's tags
    Commands+Review.swift    log time on a task or unplanned, review a day
    Commands+ProjectReview.swift  weekly project review: default and per-project interval, choose the next review,
                             review a project, drop it
    ItemDefaults.swift       ItemDefaults (priority and estimate) and what a new task (its parent's, from the nearest
                             project above that has them) or a new top-level project (the settings') starts with
    Commands+Defaults.swift  the events that give a new item those defaults
    Undo.swift               UndoStep (the events of a command and the events that take them back) and
                             LibraryState.undoStep(for:), which reads the state before the command; nil if any event cannot be undone
    Undo+Structure.swift     the inverses of ordering a day's plan, moving an item to another context, setting a project's review
                             interval or next review, reviewing a project, setting a task's mode, adding, changing and removing an entry (a removed one comes back in its place), and duplicating an item (undone by deleting the copy)
    Commands+Undo.swift      append(_:log:): writes the events of an undo or redo as new events
    Commands+Cards.swift     rename, notes and project kind, as edited on a card; add a note to and delete a note
                             from an item's notes
    NoteBullets.swift        notes seen as bullet points, one for each non-blank line (the text stays one string)
    BulkEdit.swift           BulkEdit (what a bulk edit sets: each field `keep` or `set`), BulkSummary (what several tasks hold in common
                             in each field, `Common` being `same` or `mixed`, and the tags all or only some carry), and the
                             commands that apply an edit, drop or delete to many tasks, one after the other
    LibraryExport.swift      LibraryExport (contexts, tags, items as plain Codable data, with each task's mode and entries) and LibraryState.export()
    Commands+Import.swift    importLibrary: the events that add what an export holds and the library lacks
    StructureEvents.swift    TaskDuplicated, TaskDeleted (takes the subtree), ChildrenOrdered (the order of the items filed in a project)
    Commands+Order.swift     move an item of a project one place up or down (ChildrenOrdered)
    Commands+Structure.swift duplicate an item (with its subtree), delete an item for good, make a task a project and an empty project a task
    QuickCapture.swift       pure parser for the `!a`/`!b`/`!c`/`!someday` + `<n>m` capture syntax,
                             used by Commands.capture
    LibraryState.swift       reducer (its state and the types in it are Codable, for StateSnapshot): LibraryState.replay(events) → contexts; one item store (a task and a project
                             are the same TaskItem, which also holds its mode and its entries; a kind makes it a project), tasks and projects
                             only via context(id); holds the raw global/per-context setting values, the
                             day each task is scheduled for, due dates, delegations, plan orders
    LibraryState+Items.swift capturing, filing and moving items; the lists of open and finished tasks and
                             projects derived from the store; subtree(of:), descendants(of:),
                             rolledUpEstimate(of:)
    Project.swift            Project (an item with a kind: own priority and estimate, children) and ProjectChild
    LibraryState+Completion.swift  Completed<Item> (completed or dropped); finishing an item with its subtree,
                             and reopening it
    LibraryState+Due.swift   DueDate (date + hard or target + optional minute), applying TaskDueSet and TaskDeferUntilSet (`deferUntil(of:)`, `effectiveDeferUntil(of:)`: the latest of the item's and its ancestors'), dueDate(of:) and
                             effectiveDueDate(of:) (own, else the nearest ancestor's)
    LibraryState+Calendar.swift  pure functions calendar(for:from:days:) → CalendarDay (planned, due and to follow up
                             counts per day, the item that carries a date being the one marked) and calendarEntries(for:on:today:) →
                             CalendarEntry (a day's tasks and projects, a follow-up day marked like a due date)
    LibraryState+History.swift  EventPayload.isBeyondExport (plan and review events an export cannot hold, carried
                             over by Compact Log) and the check that a rewritten log kept them
    LibraryState+Review.swift  daily review: logged time, reviewed days; pure functions dayReview(for:on:today:) →
                             DayReview (done, which also lists a series or steps task with an entry ticked that day; not done; the ended blocks not ticked, `ReviewBlock`; minutes, which add the minutes of the entries ticked that day to those typed), carryOver(in:today:) (leftovers of earlier
                             days), estimateHistory(ofTask:/ofProject:)
    LibraryState+ProjectReview.swift  weekly project review: applying its events, effective interval,
                             nextReviewDate(of:) (a chosen day, else an interval after the last review), projectsDueForReview(in:today:) → ProjectReviewItem
    LibraryState+Repeat.swift  applying TaskRepeatSet and TaskRecurred, repeatRule(of:)
    LibraryState+Structure.swift  applying the structure events; copyTask (with the subtree), shared by
                             TaskRecurred and TaskDuplicated; hasProject
    LibraryState+Lookup.swift  `items(withIDPrefix:)`: the tasks and projects (open, completed or dropped, any context) whose ID starts with some text, for Find Task by ID
    LibraryState+Tags.swift  TagItem, applying the tag events, tags(in:/of:), tasks(tagged:), taskCounts; TaskFilter
                             (text in title or notes, or `id:` and the start of an ID, any of tags, any of priorities, project, deadline, due ranges, planned day), `tasks(in:matching:today:)`, `matchingItems` (open tasks and projects that match on their own) and `isShown` (a project is shown when it or something in it passes)
    LibraryState+Contexts.swift  applying ContextDeleted: the context leaves with its items, tags, plan, blocks, reviews and settings;
                             events that still name it are ignored
    LibraryState+Cards.swift  applying rename, notes and kind events
    ContextState.swift       one context's open tasks, completed tasks and projects, inbox (the
                             tasks in no project), project tree, recursive next actions excluding
                             someday (`plannableTasks` keeps them, for the day's candidates); tasks by priority
    DayPlan.swift            the plan's types: Delegation, PlanEntry, DayPlan (slots from the day start; `doneItems`, the tasks done on the day),
                             PlanSlot (a task's stretches that stand in no block, one for each unticked entry dated the day with no block), WaitingItem
    LibraryState+Planning.swift  planning reducers and pure functions: `plannedDays(of:)` / `isOn(_:day:)` (a task is on the day of each unticked entry and open block, never on a stored day of its own), plan(for:on:today:matching:) →
                             DayPlan (ordered entries with reasons, candidates; effective hard
                             deadlines rank after priority; only tasks, never projects; DayPlan.slots(notBefore:) lays the entries from the day start, set starts first; DayPlan.layout(...) lays tasks and blocks so none overlaps, the one moved winning), waitingFor(in:today:)
    IgnoredEvents.swift      IgnoredReason (why replay set an event aside: item missing, dropped or not open, already exists, context or
                             tag missing, invalid placement, unknown setting) and `LibraryState.ignoredEvents`, the count of each
    Settings.swift           SettingKey, ThemeAccent (the eight accent names; the app colours them), Weekday,
                             Settings (typed planning numbers, the day start (a minute, 09:00 to begin with), the context's accent and the priority and estimate of a new top-level project); SettingChanged
                             event lives in Events.swift; resolves Settings from LibraryState's raw
                             values (global, then per-context override, then built-in default) and the
                             default context, as an extension (split out for file_length, not access)
  LuthorStore/               event log on disk, config, real ID generator
    EventLog.swift           EventLog protocol
    EventTypeRegistry.swift  the one table of event types: a row for each (the name written in `type`, the payload struct, its `EventPayload` case); the line codec reads and writes through it
    JSONLinesEventLog.swift  canonical log: one JSON event per line (EventLine codec); damaged lines reported as
                             LogProblem and quarantined to .rejected on repair (also a Lamport counter above 2^53, a file over 512 MB is refused, and in
                             a device file a line of another device); lines of an unknown event
                             type are skipped on read and stay in the file
    PrivateFiles.swift       every file and folder the store writes is private: folders `0700`, files `0600` (an atomic write with a private temporary, a copy made private, `restrict`)
    LogBackups.swift         BackupPolicy; automatic backups (`auto-<stamp>@<device>`, once a day, 14 kept per device), pruning (compaction backups: 5 kept),
                             `maintain` (what the app runs at start: makes existing files private, backs up, prunes); LuthorConfiguration's `logFiles()` and `backupsFolder`
    DiagnosticsLog.swift     DiagnosticsLog: `~/.luthor/diagnostics.log`, a line (time, message) for each failure, rotated to `.1` past a size, on this Mac only; `debug` lines (marked `debug:`, a larger size) only while Developer mode is on
    DeveloperMode.swift      DeveloperMode: on from a time, off by itself 24 hours later; kept per device by the app, never in the log
    JSONLinesEventLog+Append.swift  appendBytes: a private append of bytes to a file, on a fresh line if asked, `fsync`ed
    JSONLinesEventLog+Repair.swift  quarantineUnreadableLines: Repair Log moves the lines that are not events (bytes that are not text too) into `<file>.rejected`
    JSONLinesEventLog+Increment.swift  LogCursor (how far a reading got: bytes and lines per file, and a checksum of the
                             last bytes) and the scan that reads a file whole or from a cursor; `readIncrement(since:)` of the
                             logs gives only what was appended, `nil` if a file shrank, went or was replaced
    StateSnapshot.swift      StateSnapshot (the replayed state, the cursor it was read to, the last event in replay order, the damaged lines) and StateSnapshotFile: it
                             saves it to `~/.luthor/state-snapshot.json` on this Mac only (private), loads it back or `nil` (no file, damaged, another `revision`, another log or device); a disposable cache, never synced
    LibraryText.swift        a LibraryExport (tasks and projects, no history) as YAML text and back (uses Yams); reading refuses a text or file over `maxBytes` (32 MB), any alias (nodes are compared by their place in the text, so a bomb is stopped at the first), and a title, name or note over `maxTitleLength` or `maxNotesLength`; `read(contentsOf:)` checks the size before reading
    LogCompactor.swift       Settings → This Mac → Compact Log (and Disconnect, which is a compaction that names `retiring` devices and writes their records): backs up the log files and a YAML copy, rebuilds
                             the log from the library (export, then import) and carries over the plan and review events, checks it, refuses
                             a log with events of a newer build or a file that changed meanwhile, swaps it in
    CompactionHandshake.swift  request/answer/done files in the shared folder so every Mac stops writing before a
                             compaction (ids checked, unreadable or far-off times expire; a request may name `retiring` devices, which are not waited for, and who cancelled one can be told); PausableEventLog refuses appends while this Mac has stopped or was disconnected
    RetiredDevices.swift     RetiredDevice and RetiredDevices: `retired-<device>.json`, the record that a device was disconnected (written by the Mac that did it; readers leave out the device's files while it exists, and it does not append)
    DeviceDirectory.swift    ConnectedDevice and `DeviceDirectory.scan`: the devices with files in the shared folder (events, files, bytes, last activity), `setAsideFiles` (a device's files renamed `.retired-<stamp>`)
    DeviceFilesEventLog.swift  shared-folder log: appends to events-<device>.jsonl only,
                             reads the merge of every device's files (open file and sealed segments)
    DeviceFilesEventLog+Segments.swift  segments: the open file is sealed (renamed, never copied) as events-<device>+NNNNNN.jsonl once it reaches `segmentBytes` (1 MiB); a sealed segment is never written again; names, `isSegment`, `token(ofLogNamed:)`
    LogStorage.swift         the place the user chose for the log (Dropbox folder or Home Folder),
                             per device; prepares it (creates folders, copies the Home Folder log in); `folderStatus()` says if the folder
                             is inside a real Dropbox, outside one, or missing
    MachineID.swift          this Mac's own ID, made once and kept by the app, so devices that share a
                             host name stay apart
    LuthorConfiguration.swift log path (LUTHOR_LOG, default ~/.luthor/events.jsonl) or shared folder
                             (LUTHOR_SYNC_DIR) or the chosen LogStorage, device ID; makes the log
                             and its change monitor
    FileChangeMonitor.swift  polls the log file, or the device files of the shared folder, so the app
                             sees outside writes
    UUIDGenerator.swift      production IDGenerator
    SystemWallClock.swift    production WallClock: the Mac's time, to the second; `Commands.onThisMac(deviceID:)`, the commands the app uses
    TimestampText.swift      a Timestamp as the log's `at` text (`2026-12-09T11:37:01Z`, UTC, years 1 to 9999) and back; strict, no formatter
  LuthorViewModels/          @Observable view models, no SwiftUI
    LibraryViewModel+Filter.swift  the filter over the lists on screen (`filter`, a `TaskFilter`; never written to the log): `isFiltering`, `canFilter`, `clearFilter`, toggling a tag, a priority or a due range, `passesFilter`, the results column of the projects (`showsFilterResults`, `filterResults`, `showResult`, `location(of:)`); dropped when the view or context changes
    ICSDraftConverter.swift  ICSDraftConverter (an injected `TimeZone`) turns parsed `ICSEvent`s into `ImportedEventDraft`s: UTC and named zones moved to the user's, an unknown zone read as floating and counted, `DURATION`, an all-day end made inclusive; `convert(_:expandingIn:)` first expands the repeating events; ICSConversion also counts the repeats not understood and the events skipped
    CalendarImportSession.swift  CalendarImportSession: one import of an `.ics` file: the days chosen (held to the file's days and the furthest day the settings allow), `importEvents()`, and the events the file no longer has, removed by `removeMissing(_:)` once confirmed
    LibraryViewModel+CalendarImport.swift  `beginCalendarImport(text:name:context:)`, the imported events of a day, and the commands the session writes through; `planEvents`, `planAllDayEvents`
    CalendarSource.swift     CalendarSource (a subscribed calendar: name, context, and whether and how often this Mac refreshes it by itself; no address), the CalendarFetching and CalendarURLVault protocols (the network and the Keychain stay outside), InMemoryCalendarURLVault, UnavailableCalendarFetcher
    LibraryViewModel+CalendarMatch.swift  `matchedTask(of:)`, `matchCandidates(matching:)`, `matchEvent`, `unmatchEvent` (undoable)
    LibraryViewModel+CalendarAutoRefresh.swift  Refresh automatically: `setCalendarAutoRefresh` (the switch and minutes of a source, kept per Mac with the list), `refreshDueCalendars()` (what the app's timer calls: each ticked source whose minutes have passed since it was last fetched is fetched and imported, no message on failure, only a diagnostics line), `calendarRemovalOffer(of:)` (the events a refresh found the calendar no longer has, waiting for the user's confirmation, never removed by itself) and `dismissCalendarRemovalOffer(of:)`
    LibraryViewModel+CalendarSources.swift  add and remove a calendar source (the secret address goes to the vault only, `onCalendarSourcesChanged` keeps the list per device), `refreshCalendarSource(_:)`: fetch and import in one action, with the removal offer of a file import
    LibraryViewModel.swift   LibraryViewModel: current context, navigation section, picked priorities,
                             project columns, list, drops, injected clock; the card being edited
                             (`editingCard`), with edit, cancel and save (a task's and a project's card share one draft) and
                             a project's rolled-up estimate in LibraryViewModel+Cards.swift; SidebarItem/NavigationSection/
                             ColumnEntry/ProjectColumn/TaskCardDraft types live in LibraryViewModel+Types.swift, settings
                             methods in LibraryViewModel+Settings.swift, the day shown, plan and
                             delegation actions and the day's layout, worked out once for each present, in LibraryViewModel+Today.swift, the calendar's days,
                             the day picked, due dates and their times, and a planned task's start time in LibraryViewModel+Calendar.swift, logging time and
                             reviewing a day (closing it ticks the ended blocks left ticked, `toggleReviewBlock` unticks one) in LibraryViewModel+Review.swift, starting and stopping a task now and giving it times in LibraryViewModel+Running.swift, splitting a task into steps (one task, two steps and a block each, or the second step with none when deferred; the times are in SplitEditor.swift) in LibraryViewModel+Split.swift; ticking a block (`tickBlock`, with Done for now or Finished) is in LibraryViewModel+Blocks.swift, the weekly project review (due list, mark
                             reviewed, intervals, drop) in LibraryViewModel+ProjectReview.swift, the Tags view, tagging and the
                             candidate filter in LibraryViewModel+Tags.swift, repeating tasks (set, stop,
                             skip) in LibraryViewModel+Repeat.swift, duplicating, deleting for good and
                             Add Tasks in LibraryViewModel+Structure.swift, a new item started from a column's plus button (a draft in
                             `newItem`, kept by OK) in LibraryViewModel+NewItem.swift, the priorities view's lists (`priorityGroups`, a task added from the bottom of one, and `addTaskOnShownDay` and `addTaskOnCalendarDay`, a task added for the day Today shows or the Calendar has picked) in LibraryViewModel+PriorityLists.swift, notes
                             on a card, deselecting a column, the project card that replaces a list (`projectCardOpen`, `toggleProjectCard`) and the card the last column shows (`cardTarget`), and going back from the priorities or today to a task's project (`showInProjects`), in LibraryViewModel+Columns.swift, and the card's repeat summary in RepeatSummary.swift,
                             reading the log and
                             filling the published state (columns, lists, completed items), `observing(_:)` (how a view reads the unobserved state) and text export/import in
                             LibraryViewModel+Presenting.swift (split for file_length), with `ignoredEventLines`, the events replay ignored by reason, shown in Settings → This Mac
    ViewStateModels.swift   DayModel (the day, its plan, the calendar and review, the drag in progress), TagsModel,
                             WeeklyReviewModel, SettingsModel (contexts and settings), BrowserModel (projects, columns, path, list sorts),
                             ListedModel (the tasks listed, completed and dropped) and SelectionModel (selection, card, item being added):
                             each in a class of its own, so a view reads one without being told of another's;
                             LibraryViewModel+ViewStates.swift forwards their properties, so callers are unchanged
    ListColumn.swift         ListColumn (done, duration, priority, when): a column of a list that its header can turn on and off
    CompletedWindow.swift    CompletedWindow (all, past day, 3 days, week, none): how far back the completed items listed reach (`completedWindow(ofList:)`, chosen from a header's popover; each view keeps its own, kept per device through `onCompletedWindowsChanged`, and `listsCompleted(ofList:)` says which lists offer it; `LibraryViewModel.completedWindow` is the one of the view shown)
    FutureWindow.swift       FutureWindow (all, 1 day, 1 week, 1 month, none): how far ahead the tasks of a view reach, by the sooner of due and scheduled (`futureWindow(ofList:)`, kept per view and per device through `onFutureWindowsChanged`)
    LibraryViewModel+ListColumns.swift  the columns each view shows (kept per device by the app through `onListColumnsChanged`), `toggleColumn`
    LibraryViewModel+ColumnWidths.swift  the width of each column of the browser, dragged from the grip at the foot of its edge (kept per device through `onColumnWidthsChanged`), and the widest title a column shows, for fitting it
    ListSort.swift           ListSortKey, ListSort: how a list is sorted from the header above it (title, created, due,
                             duration, priority; a way of showing the list, never written to the log)
    LibraryViewModel+ListSort.swift  the sort of each list and the click on a header cell (`sortBy`), applied when presenting
    LibraryViewModel+Bulk.swift  several tasks selected together (`setSelection`, `selectedIDs`), the bulk card (`bulkCard`),
                             and tagging, editing, dropping and deleting them as one step to undo
    LibraryViewModel+ProjectColumns.swift  the Projects view's columns: the top level lists the top-level projects (the tasks in no project are the inbox's), then a column for each project on the path; `Completion`, the completed items listed beside the open ones
    LibraryViewModel+Diagnostics.swift  `onDiagnostic`: unreadable lines and failures to read the log, told once each, for the app's diagnostics log; with `isDeveloperMode`, `debug` lines for the commands written and the reloads, by event type and the first eight characters of IDs
    LibraryViewModel+Lookup.swift  `findItem(byID:)` (Developer menu → Find Task by ID…): shows the task or project an ID, or the start of one, names, in its context
    LibraryViewModel+Tips.swift  the header's tip of the day (`tip`, picked on activation, dismissed for the day, previewed from Settings without a write) and the tips edited in Settings, none kept for Undo
    SplitEditor.swift        SplitTimes (the two parts of a split task), TimesEditor (the start and end of one task, with Keep original duration) and SplitEditor: the split a task starts with (halves when not started, A ends now when under way) and the edits of its
                             times (with the estimate respected a change to A moves B so they still add up; an end not after its start is refused)
    TimesForm.swift          TimesForm: the form behind Edit Times, one TimesEditor and one SplitEditor under a Split into steps tick (unticked keeps B's times for the same form), sharing Keep original duration and Defer
    LibraryViewModel+DayNeighbours.swift  DayNeighbours, `neighbours(ofTask:)`/`neighbours(ofBlock:)`: the end of what comes before a task or block on the calendar and the start of what comes after, for Previous Task and Next Task
    LibraryViewModel+DoneItems.swift  `showDoneItems` (the Show done items tick of the candidates header, kept per device through `onShowDoneItemsChanged`), `doneItems` (the rows of the Done section, from `DayPlan.doneItems`) and `listScroll`, the request to scroll the candidates list to the row of a task picked on the grid (`ListScroll`)
    LibraryViewModel+Entries.swift  a task's mode and entries on its card: `mode(of:)`, `setMode`, `entries(of:)`, add (a new entry of a task in steps mode starts unticked), change, tick (it takes its block's times or the time now) and remove an entry, each one step to undo, and `entryDetail`, the `2024-03-22 14:33 30m` shown before an entry's text
    LibraryViewModel+Blocks.swift  the blocks of the day shown: add an untracked block or a block of a task, another block of a task in the first gap after its latest block, change times, move and preview a drag (a task's block drags like an untracked one), remove, tick, untick and `toggleBlock` (a checkbox); `canAddAnotherBlock` (steps or series, still open); `undoFinished` (Reopen a completed task or untick a block); a ticked block of a task drags like any other
    LibraryViewModel+BlockEntries.swift  Task finished (`finishTask`), `endsWithTaskFinished` (steps and series have a square tick), `detail(of:in:)` (an entry with a block shows the block's day, start and length) and the hover that highlights a block and its entry
    LibraryViewModel+DayOrder.swift  moving a task or block earlier or later on the day's calendar (`moveInDay`, `moveBlockInDay`): swaps it with the neighbour
    LibraryViewModel+DrawTask.swift  `drawnSpan(between:and:)` (a span drawn on the day's hour grid, snapped to five minutes, free or not) and `addTaskDrawn(between:and:)`: the new task a drawn span starts, with its start (`NewItemDraft.startMinute`) and estimate
    DayGridLayout.swift      DayGridLayout (the hour grid always runs to the end of the day as the settings say, has 32 points of room above and below, and on today brings the now line to the golden ratio of the viewport) DayZoom (the zoom steps of the grid, 24 to 240 points an hour) and the arithmetic that keeps the middle of the viewport in place across a zoom (the grid top and viewport are measured by the app)
    LibraryViewModel+DragGrab.swift  `beginDrag`, `landingMinute(forPointer:)`, `endDrag`: a block dragged on the day calendar keeps the distance of the pointer from its top
    LibraryViewModel+Waiting.swift  `setFollowUp(of:to:)`: set or clear a waiting task's follow-up day, keeping who and since when
    LibraryViewModel+Undo.swift  undo and redo of this session's commands (stacks kept in the view model, unlimited,
                             not persisted); `perform` records each command that can be taken back
    LogCatchUp.swift         LogSnapshot (state, held events, log cursor, damaged lines) and LogCatchUp.run, which brings a snapshot
                             up to the log, saves the state (StateSnapshotFile) every `interval` events and lets go of the events held, reads the whole log
                             if an event sorts before what a saved state stands for; no actor, so `reloadInBackground()` (LibraryViewModel+Reload.swift, with `reload()`) runs
                             it off the main actor and swaps the result in
    ClockText.swift          clockText(_:), minutes after midnight as 09:00
    StorageController.swift  where the log lives: first-start choice and Settings → This Mac, its folder warning, and its Compact Log button
    StorageController+Devices.swift  Connected Devices: the device list, disconnect (typed name for a device that wrote in the last 30 days), force, stay connected, forget, and for a Mac that was disconnected rejoin or start fresh
    CardDone.swift           the label of the card's Task Done button (Done This Time for a task with a repeat rule); the actions are `completeFromCard` and `canCompleteFromCard` in LibraryViewModel+Entries.swift
    CardEstimate.swift       where the estimate of a card stands and what it is called: a task's is "Each block", directly under its Entries; a project's is "Estimate", among its fields
    EstimateScale.swift      the estimate slider's logarithmic scale, 5 minutes to a week, and estimate labels
    NoteLinks.swift          finds web addresses in plain-text notes, so cards can link them: `http://`, `https://` and `www.` (which becomes `https://`) only, never `javascript:`, `file:` or another scheme
App/                         Xcode project for the SwiftUI Mac app (`make app`)
  Luthor/                    LuthorApp (wiring, menus, ⌘,) + thin views (LibraryView: window, top bar
                             with search and context switcher, capture; NavigationRailView: icon
                             rail, Settings pinned to the bottom; PriorityColumns: the priorities view's picker and its list for each priority, with an add button; ColumnBrowserView: the columns of
                             the view picked and the card at their end; ProjectColumnsView: a project's column, ended by a plus button and, while an item is being added, a box with its title; NewItemViews: the card
                             of an item being added, in edit mode; CardViews: the task card column, the project card in the
                             last column while the pencil on the project's row is pressed, replacing its list (the fields of an open item are CardLiveFields, changed by clicking and kept at once, with no edit mode; CardTimeField: the time picker after the day of the Deadline row; CardProjectPicker: the project tree pulldown at the top of a card; CardFieldsForm is the form of a new item's card); NotesViews: notes
                             as deletable bullets with clickable links and a field that adds one; LinkedText: a note as an AppKit text view, so
                             the pointer is a hand over a link; SettingsColumnsView: Global/Contexts/This Mac setting families (Contexts: the list of contexts with a plus button right under the last context that adds one, then the settings of the one picked),
                             then the individual settings of the one picked; TodayView: the candidates with a
                             Waiting for toggle, leftovers (their rows are PlanRowView: a chevron on hover, double click or the menu adds one or several selected to the plan), the day header, Plan / Review toggle, delegate dialog;
                             TimesViews: the Edit Times sheet (start and end with Now, Previous Task and Next Task, Keep original duration, Split into steps) and TimeRow, one time with those buttons; DayBlockViews: a block of untracked time on the grid; EntryViews: the mode picker of a task's card and its list of entries (Steps, History or Entries, with tick boxes, days and minutes and a field that adds one); EstimateSlider: the slider that sets an estimate; BlockSizing: how tall a block is on the grid, the compact look of short ones and the label a dragged block carries; DoneViews: a done task or ticked block on the grid (a click shows its card, it drags, has Edit Times… and takes back with Reopen or Mark Block Not Done), TickBlockItems, the menu items that tick a block, and BlockTickButton, the round or square tick of a planned task; DayDropDelegate: a drag over the hour grid;
                             GridScrollKeeper: keeps the middle of the day grid in place while it is zoomed (AppKit scroll view);
                             DayCalendarView: the day as an hour grid with a plus button that adds a task for it, a span drawn on an empty place that begins one, zoom, drag and drop (ClockDates: a time of day as a date for the date pickers and back),
                             DayGridFocus: where the day grid scrolls to (the block it was asked to show, the time now, or the day start) and the anchors that scrolling brings to the middle,
                             set start times;
                             CalendarImportViews: File > Import Calendar… sheet (the days, notes on what was guessed, the events the file no longer has with a tick each) and Settings → Calendar (the Import Calendar… button, Furthest calendar import, the subscribed calendars with Refresh, Refresh automatically with its minutes and the offer to remove what a refresh found missing, the form that adds one); LibraryView also runs the once-a-minute timer that calls `refreshDueCalendars()`; CalendarSourceStorage: the Keychain vault of the secret addresses and the URLSession fetcher; LibraryFileImports: the File menu's file pickers; DayEventViews: an imported event on the hour grid and the all-day strip above it, each with the menu and sheet that match it to a task;
                             DoMenu: Do in a task's context menu, a submenu of Today, Tomorrow and the days to a week from today;
                             CalendarView: the list of days and the tasks of the one picked, with a plus button at the end of the tasks that adds one for it;
                             ReviewView: the day looked back on, time fields, deciding, closing the review; ReviewBlockViews: the ended blocks with their tick boxes;
                             BulkCardViews: the card of several tasks selected together (fields greyed where they differ);
                             TagsView: the Tags view's tag column;
                             FilterBarViews: the search box and the Tags, Priority and Dates filter buttons in the top bar, and the chips that show what is set; FilterResultsColumn: column 0 of the projects while filtered, listing every match with where it is filed;
                             TipViews: the tip in the header, and Settings → Tips (switch, list of tips, add field);
                             RepeatViews: the card's Repeat field and line and the Repeat context menu;
                             TaskRowCells: the cells of a task row; ListSortHeader: the sticky table header above a list, a cell for each column; ResizableColumn: the grip at the foot of a column's edge that resizes it, with ColumnResizeHandle, its AppKit view (resize pointer, drag, double click to fit);
                             WeeklyReviewView: the weekly review's due list, project card with its
                             buttons, and the project review menu items;
                             DeveloperModeSupport: where Developer mode is kept (the app's defaults), the Developer menu (Developer Mode, Find Task by ID…, Copy ID, Reveal Diagnostics Log) and the Find Task by ID sheet;
                             StorageSetupView: the first-start modal and the This Mac settings; ConnectedDevicesViews: the Connected devices section with its Disconnect sheet, and the sheets of a Mac that was disconnected or is being disconnected;
                             Theme: the accent of the context shown as `@Environment(\.theme)`, type styles and the mountain
                             mark; AppearanceSettingsViews: the accent swatches of Settings → Global and Contexts;
                             Assets.xcassets: the app icon)
Tests/
  LuthorTestSupport/         shared fixtures: event builders, InMemoryEventLog, StubCalendarFetcher (no network),
                             SequentialIDs, TemporaryDirectory, syntheticLog(years:) (years of heavy use),
                             ScenarioTrait (`.scenario("<area>", "<scenario>")`: the OpenSpec scenario a test covers; `make specs` reads it)
  LuthorPerformanceTests/    launch and action timings on synthetic logs (`make bench`); loose budgets, numbers printed
  Luthor<Module>Tests/       unit tests, one target per module; LuthorStoreTests holds the golden log
                             (Fixtures/golden-log.jsonl): a line for every event type, must always replay to the
                             library in Fixtures/golden-state.yaml, which says what the log means
  LuthorAcceptanceTests/     end-to-end flows via the view models (`make test-acceptance`);
                             AppHarness.swift launches the app's view model on a real log
openspec/                    OpenSpec: config.yaml, specs/<area>/spec.md (what the app does today), changes/ (proposed, not built yet, and archive/)
.agents/skills/  .claude/skills/  the OpenSpec skills (openspec, -propose, -explore, -apply-change, -archive-change, -sync-specs, -update-change; `.claude/skills/` links to `.agents/skills/`), the caveman skills, tdd and next-priority-issue
docs/brand/                  source SVG and PNG of the app icon (the README masthead)
scripts/                     commit-message, coverage, pins (check-pins.sh: what a build depends on is pinned, OpenSpec included; check-specs.mjs: every OpenSpec scenario has a test that names it and every name is a scenario, with test-check-specs.sh; select-xcode.sh: the Xcode of the major in .xcode-version), retries (retry-without-runner.sh: runs a CI run again while GitHub has no runner for it) and architecture checks (check-architecture.sh: domain imports and
                             purity, layer boundaries, this code map), next-version.sh (release tag
                             from Conventional Commits, app-version.sh: the version About Luthor shows, check-version-tag.sh: a release tag is vX.Y.Z, latest-version-tag.sh: the highest release tag in the history, where the next version counts on from, describe-version.sh: the Makefile's version, counted from it,
                             migrate-view-to-context.sh: the one-off log migration, to delete once every Mac has run it),
                             with their shell tests
.githooks/  infra/ (Terraform for the GitHub repo settings; only main.tf and imports.tf are this repository's own, frip manages the rest and terraform.yml)
mk/                          common.mk: the make targets shared with other repositories, managed by frip
.github/workflows/           CI (make qa), PR title check, release (on main pushes, and v* tags: a read-only build job, then a publish job
                             with the checksum, provenance attestation and a draft made public last), retry (up to three times, when GitHub had no runner for a job of CI or release)
```

Dependencies point inwards: `LuthorStore` and `LuthorViewModels` depend on
`LuthorDomain`; nothing depends on the app.
There are no projections, SQLite or sync modules yet; the reducer's state is
the only read model. Commands are in [Commands](#commands).

**Keep this map current.** A PR that adds, removes, renames or moves a
module, target or top-level folder, or a file listed above, updates this map
in the same PR.

## Workflow

**Behaviour is specified in OpenSpec, then built test-first.** `openspec/specs/<area>/spec.md` holds what the app
does today as requirements (SHALL) with WHEN/THEN scenarios; `docs/guide.md` and `docs/event-reference.md` describe
the same behaviour for the user and for the log, and the three agree. Every area the guide describes has a spec, one folder
for each in `openspec/specs/`; a feature with no area yet gets its spec in the change that adds it.

- A change to behaviour in an area that has a spec starts as an OpenSpec change: `openspec/changes/<name>/` with a
  proposal, design, tasks and a delta spec of ADDED, MODIFIED or REMOVED requirements. Decide the spec before the
  code. A bug fix that makes the app do what its spec already says needs no change; one that shows the spec was wrong
  or silent does
- A scenario is covered by a test that carries the trait `.scenario("<area>", "<scenario name>")` (defined in
  `LuthorTestSupport`), as in `@Test("finishing it again adds another entry", .scenario("repeating-tasks", "Finished
  again"))`. One test may carry several, and one scenario may be covered by several tests, in any test target
- `make specs` (part of `make lint`, so of CI and the pre-merge check) fails on a scenario in `openspec/specs/` with
  no test, a trait naming a scenario that does not exist, and a scenario named twice in its spec. It reads the specs
  through the `openspec` command (`npm install -g @fission-ai/openspec@2.4.1`, the version CI pins) and the traits
  from the Swift sources. Scenarios of a change in `openspec/changes/` are not checked until the change is archived
  (`/openspec-archive-change`), which moves them into `openspec/specs/`; tag their tests in the same PR
- When a scenario changes, change its traits; when one is removed, remove them

**The change cycle: explore, propose, apply, archive.** Follow it in this order, one skill for each step, and invoke
the skill (`/openspec-explore`, `/openspec-propose`, `/openspec-apply-change`, `/openspec-archive-change`) rather than
doing its work by hand. A user's "go", or answers to your questions, is not a reason to skip a step.

1. **Explore** (`/openspec-explore`): read the issue, the code and the specs, and report findings and open
   questions. No code, no OpenSpec files, no branch and no PR. Asked to "explore" or "look at" an issue, stop here
2. **Propose** (`/openspec-propose`): write the change's proposal, delta spec, design and tasks. OpenSpec files and a
   **draft** PR only: no code, no tests, no Xcode edit, in this step or in the same turn as the proposal. Open the draft
   PR from the feature branch once the proposal is pushed, then **stop and wait for the user's review**. A bug fix whose
   spec is already right needs no change: say so, and go to apply
3. **Iterate** on the proposal (`/openspec-update-change`) for as many rounds as the user wants, on the same branch and
   PR. Changed requirements change the spec first, never only the code
4. **Apply** (`/openspec-apply-change`), only once the user has accepted the proposal: tests first, then the code
   (TDD below), ticking `tasks.md` as you go. When the build is done, the docs check is done and the change is
   archived (step 5), mark the PR **ready for review**
5. **Archive** (`/openspec-archive-change`) in the same PR that builds the change, before it is marked ready, so its
   scenarios are in `openspec/specs/` and `make specs` checks their tests. A PR with its change still in
   `openspec/changes/` stays a draft

If you find yourself about to write code with no accepted proposal for a behaviour change, stop and go back to step 1
or 2.

**MANDATORY TDD — no exceptions.** Every change to behaviour starts with a
failing test. This applies to the domain, reducers, projections, sync and
view models alike.

1. Write a failing test FIRST
2. Run it — confirm it fails for the expected reason (missing behaviour,
   not a compile error or a typo)
3. Write the minimal implementation to make it pass
4. Run the whole suite — all green
5. Refactor with tests green
6. Run the full QA (see below) before opening a PR

**Never write production code before a failing test for it exists.** Code
written before its test is deleted and rewritten test-first. A test that
passes the first time it runs proves nothing; fix the test until you have seen
it fail.

Bug fixes start with a test that reproduces the bug.

**Outside-in.** Work on a plan, or a slice of one, starts with its acceptance
tests: one per user-visible flow the slice promises, in
`Tests/LuthorAcceptanceTests`, named BDD-style from the plan's wording. Watch
them fail, then drive the implementation with unit tests (the loop above)
until they pass. The slice is done when its acceptance tests are green; they
stay red on the branch until then, and are never skipped to get there

Reference: `.claude/skills/tdd/SKILL.md`

To pick and work the most important open issue (P1, then P2, then P3), run
`/next-priority-issue` (`.claude/skills/next-priority-issue/SKILL.md`).

### What to test where

- **Domain and reducers**: the bulk of the tests. Given events → expect state.
  Table-style tests with `@Test(arguments:)` are preferred
- **Replay and merge**: same events in shuffled orders produce identical state;
  duplicate events are idempotent; after the freeze, old event formats
  still decode
- **Projections**: GRDB against an in-memory `DatabaseQueue()`; projection
  built from events equals the reducer's state
- **Sync**: against an in-memory fake transport conforming to the sync
  protocol. Two simulated devices writing concurrently converge
- **UI**: keep views thin and test their view models. No snapshot or UI tests
  unless a plan asks for them
- **Acceptance**: end-to-end user flows (capture, list, complete…) driven
  through the view models against a real log in a temporary
  directory. They live in `Tests/LuthorAcceptanceTests`, apart from the fast
  unit tests in the per-module targets, and run on their own with
  `make test-acceptance`. Keep them few: one per user-visible flow

## Decision Order

Prioritize:

1. Correctness (and never losing user data)
2. Passing tests
3. Simplicity
4. Existing patterns
5. Minimal diffs

Speed of capture and interaction is a feature: do not regress it.

## Swift

### Tooling

- Swift 6 toolchain, strict concurrency on
- Swift Package Manager. Domain, store and sync live in a Swift package so
  they build and test with `swift test` without Xcode; the SwiftUI app target
  depends on it
- Swift Testing (`import Testing`, `@Test`, `#expect`) for new tests
- `swift-format` for formatting, SwiftLint for linting
- GRDB for SQLite
- Remote agent sessions may have no Swift toolchain. Install one before writing
  code; never ask the user about it and never push unbuilt code to see what CI
  says. On Linux (CI uses `swift:6.4`):

  ```bash
  mkdir -p /opt/swift-dl /opt/swift && cd /opt/swift-dl
  curl -sSfL -o swift.tgz https://download.swift.org/swift-6.4.1-release/ubuntu2404/swift-6.4.1-RELEASE/swift-6.4.1-RELEASE-ubuntu24.04.tar.gz
  tar xzf swift.tgz -C /opt/swift --strip-components=1
  export PATH=/opt/swift/usr/bin:$PATH
  ```

  (keep the `usr` folder: Swift 6.4 does not find its compiler without it;
  adjust `ubuntu2404` and the file name to the OS and architecture), then
  `make tools` and run `make lint` and `make test`. Only if the download is
  refused write the tests first, push, and use CI as the build: the fast
  `linux` job (`make test-linux`, package only) reports in minutes, the macOS
  job (`make qa`) is the full check, fixing what it reports. The Mac app
  (`make app`) needs Xcode, so only CI builds it. `Package.resolved` is tracked
  and builds use it as it is (`--force-resolved-versions`): do not delete it,
  and commit a change to it only when a PR updates a dependency on purpose

### Commands

The `Makefile` is the single entry point, locally and in CI. `mk/common.mk` holds the targets that other
repositories share: frip manages it, so don't edit it here:

```bash
make help       # list the targets (the default goal); every target carries a `## description` for it
make setup      # once: install the pinned SwiftLint into .tools/ (make tools) and point git at .githooks/ (make hooks)
make fmt        # apply swift-format
make lint-fix   # apply SwiftLint's automatic fixes, then swift-format
make lint       # swift-format lint --strict + SwiftLint
make test       # swift test, without coverage; narrow with ARGS="--filter <TestName>" while doing red/green
make test-scripts  # the tests of scripts/ (test-make-help.sh: every .PHONY target is in make help)
make test-hooks # the tests of .claude/hooks/
make architecture  # scripts/check-architecture.sh: domain purity, layer boundaries, code map (part of make lint)
make specs      # scripts/check-specs.mjs: every scenario in openspec/specs has a test with its `.scenario` trait, and every trait names a scenario; needs node and openspec (part of make lint)
make pins       # scripts/check-pins.sh: Actions by SHA, container digest, SwiftLint checksum, Xcode major, Dependabot, secret scanning (part of make lint)
make test-cov   # swift test with coverage; fails under 90% line coverage of Sources/
make test-unit  # unit tests only (skips LuthorAcceptanceTests and LuthorPerformanceTests)
make test-acceptance  # end-to-end acceptance tests only
make bench      # launch and action timings on synthetic 1, 3 and 5 year logs (LuthorPerformanceTests)
make test-linux # swift build + swift test of the package; the Linux CI job, no Xcode needed
make app        # xcodebuild the Mac app (App/Luthor.xcodeproj)
make install    # build and install the app (/Applications)
make dist       # zip the app into .build/dist, as a release does
make infra      # Terraform: show changes to the GitHub repo settings, apply on yes (needs the variables in .env_template)
make qa         # lint + build + every test with coverage + app, exactly what CI runs
```

SwiftLint is pinned by `SWIFTLINT_VERSION` and the checksums of its downloads
(`SWIFTLINT_SHA256_*`) in the `Makefile`; swift-format comes with the Swift
toolchain. CI pins every Action to a commit SHA (with a `# vX.Y.Z` comment),
the Linux job's `swift` image to a digest and the Xcode to the major version in
`.xcode-version`; Dependabot proposes newer Actions and Swift packages
(`.github/dependabot.yml`), and the image digest and checksums are updated by
hand with a new Swift or SwiftLint. Run `make qa` locally before pushing.
Keep these instructions in sync.

### Rules

- Value types (`struct`, `enum`) for events and domain state
- Events are `Codable`, `Sendable`, `Equatable`
- No force unwraps (`!`) or `try!` outside tests
- No global mutable state, no singletons
- Dependencies (clock, ID generator, store, transport) are injected through
  initialisers or protocols
- Errors are typed and thrown; do not swallow them with `try?` in the store
  or sync layers
- Concise doc comments for public, non-obvious declarations only
- Minimise lint suppressions; document every one

### Testing

- Tests never touch the network, the real Dropbox account or the user's data
- Use in-memory SQLite and in-memory fakes; no mocking frameworks
- Fixed clocks and seeded ID generators for deterministic results
- Shared fixtures (event builders) live in a test support target
- One behaviour per test, named for the behaviour it checks
- Name suites and tests BDD-style, so they read as Given/When/Then specs. The
  suite names the situation, the test names the outcome, and together they
  read as a sentence. Function names stay short camelCase for `--filter`:

  ```swift
  @Suite("When the inbox is empty")
  struct EmptyInboxTests {
    @Test("adding a task shows it in the list")
    func addingATaskShowsIt() { … }
  }
  ```

  Applies to unit and acceptance tests alike, with Swift Testing only (no
  Quick, Nimble or Gherkin). Existing tests are renamed when next touched,
  not en masse

## Data & Secrets

- Never commit a database, an event log or Dropbox tokens
- OAuth tokens go in the Keychain, never in files or `UserDefaults`
- Secrets come from the environment or the Keychain, never from the repo
- Any change that could lose or corrupt the event log needs a test proving
  the log survives it
- Files and folders the store writes (log, backups, handshake files, diagnostics) are
  private (`0700`/`0600`): write them through `PrivateFiles`, and test with `stat`

## Commits & Branches

### Commits

- [Conventional Commits](https://www.conventionalcommits.org):
  `<type>(<scope>): <subject>`, e.g. `feat(domain): add TaskDeferred event`
- Common types: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `build`,
  `ci`, `chore`
- Small, atomic commits
- Imperative present tense
- Subject ≤ 72 chars
- Reference issues when relevant

### Branches

- `feature/<name>`
- `fix/<name>`

Work on the branch the user specifies. If their prompt names one, use it
without asking.

A remote session may name a `claude/...` branch as its default. Ignore it:
always cut `feature/<short-name>` (or `fix/<short-name>`) from `origin/main`
and push that branch. This is explicit permission to push it.

**IMPORTANT: always cut a new branch from the latest `origin/main`, never
from a local `main`, which may be stale.** Run `git fetch origin main` first,
then `git checkout -b <branch> origin/main`.

**Before creating a branch**, check for an existing open PR (`gh pr list
--state open`, or the GitHub MCP tools). If an open PR covers the same area,
commit to its branch instead of creating a new one.

**To bring in `main`**, rebase the branch onto it and force-push with
`--force-with-lease`; do not merge `main` into it. Merge only when a rebase is
too messy (many conflicting commits, or a branch others are also pushing to).

## Pull Requests

- Keep PRs focused
- Avoid unrelated refactors
- Include tests for behaviour changes
- Update relevant docs and plans (checklist below)
- Ensure CI passes

### Docs check, before every PR is ready for review

Do this unasked, and again after any later push that changes behaviour,
commands or setup. The user should never have to ask whether docs are current.

- `README.md` describes what the app and every `make` target do now:
  new features, changed shortcuts, install paths, setup steps
- `openspec/specs/` says what this PR does: a requirement or scenario it adds, changes or removes is in the spec
  (a change in `openspec/changes/` that the PR builds is archived in the PR), and the tests carry the traits
- `docs/guide.md` (the user guide) covers every user-visible feature and
  shortcut this PR adds or changes, and nothing that is not shipped yet
- `docs/ui-reference.md` (and its figures in `docs/images/ui/`) names every
  part of the UI. A PR that adds, removes, renames or moves a visible part
  (a column, button, field, toggle, view) updates the table and the figure
  in the same PR. Figures use made-up text, never real tasks or projects. You
  cannot run the app here, so ask the developer to upload fresh screenshots
  of the changed view, replace the real text with fake text, and number the
  parts as the page does
- The PR closes the issues it finishes (`Closes #N`); a decision that changes
  a plan goes into that plan, one line, not a log of the work
- A plan finished as a whole is archived (see [Plans](#plans))
- The [Code map](#code-map) and [Commands](#commands) in this file match the
  tree and the `Makefile`
- Say in the PR, or the reply that asks for review, that these were checked

### Title & Body

- Title: Conventional Commits format, same rules and types as commits
  (`<type>(<scope>): <subject>`), ≤ 50 chars. CI fails a PR whose title
  does not match
- Body: concise summary of changes, not implementation details
- Body: reference issues with `Closes #N` when relevant

## Failure Policy

- Never ignore failing tests
- Never disable, skip or delete tests to pass CI
- Never bypass lint/type failures without explanation
- Never merge broken builds
- Surface blockers clearly

## Agent Constraints

- Prefer minimal diffs
- Preserve existing architecture unless intentionally changing it
- Reuse existing patterns
- Avoid unnecessary dependencies; every new package needs a reason in the PR
- Avoid rewriting working code without reason
- Keep changes reviewable

## Enforcement

- CI via GitHub Actions runs `make qa` (the required check is still named `make check-ci`, in `ci.yml` and `infra/`): lint,
  format check, build, `swift test` with a 90% line-coverage gate on
  `Sources/` (`COVERAGE_MIN` in the `Makefile`), Mac app build. The same
  command runs locally
- `scripts/check-specs.mjs` (`make specs`, part of `make lint`, so of the Mac job) fails on a spec scenario with no
  test, a `.scenario` trait naming no scenario, and a scenario named twice. CI installs the OpenSpec version
  `scripts/check-pins.sh` makes it pin. The Linux job has no node and does not run it
- `scripts/check-architecture.sh` (`make architecture`, part of `make lint` and the Linux job) fails on a domain
  import, a clock, UUID or randomness in the domain, SwiftUI/AppKit outside `App/`, GRDB or Dropbox code in the domain
  or view models, and a source file missing from the code map (or a map entry with no file)
- A PR that touches only `docs/`, `.claude/`, `infra/`, `LICENSE`, `README.md`, `CLAUDE.md`, `.github/workflows/pr-title.yml`, `.githooks/` or `.env_template` skips the
  `linux` and `check` jobs (a `changes` job in `ci.yml` decides; the skipped required check counts as
  passing). `AGENTS.md` is not exempt: `make architecture` checks its code map
- CI checks that PR titles are Conventional Commits
- A merge to `main` with a `feat`, `fix`, `perf` or breaking (`!`) commit since
  the last tag runs `make dist` on CI and publishes a GitHub Release at the
  version `scripts/next-version.sh` works out from the Conventional Commit
  titles (this is why PR titles must be exact). A hand-pushed version tag
  (`v0.x.y`) publishes that version instead; PRs that change the `Makefile`,
  that script or that workflow run the same build without publishing
- Git hooks for local development, installed with `make hooks`:
  `pre-commit` runs format check and lint, `commit-msg` checks the message
  is a Conventional Commit. Do not bypass them with `--no-verify`
- All checks must pass before merge
