# Code map

What is where today. It is long: search it for a file, a type or a word, and grep the sources for anything finer.

A pull request that adds, removes, renames or moves a module, a target, a top-level folder or a file listed
here updates this page. `make architecture` fails when a source file is missing from it, or when it names one that is gone.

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
.agents/skills/  .claude/skills/  the OpenSpec skills (openspec, -propose, -explore, -apply-change, -archive-change, -sync-specs, -update-change; `.claude/skills/` links to `.agents/skills/`), the shared deai, ponytail, tdd and troglodyte skills, and next-priority-issue, which is this repository's own
docs/brand/                  source SVG and PNG of the app icon (the README masthead)
scripts/                     commit-message, pins (check-pins.sh: what a build depends on is pinned, OpenSpec included; check-specs.mjs: every OpenSpec scenario has a test that names it and every name is a scenario, with test-check-specs.sh) and architecture checks (check-architecture.sh: domain imports and
                             purity, layer boundaries, this code map),
                             migrate-view-to-context.sh: the one-off log migration, to delete once every Mac has run it),
                             with their shell tests and those of mk/swift/ and .github/scripts/
.github/scripts/release-swift/  what the release workflow calls, shared through frip: next-version.sh (release tag from Conventional Commits), check-version-tag.sh (a release tag is vX.Y.Z)
.github/scripts/code-changed.sh  whether a pull request reaches the code, asked by the shared CI
.githooks/  infra/ (Terraform for the GitHub repo settings; only main.tf and imports.tf are this repository's own, frip manages the rest and terraform.yml)
mk/                          the make targets shared with other repositories, managed by frip: common.mk, and swift.mk with its scripts in mk/swift/ (coverage-report.sh and check-coverage.sh; latest-version-tag.sh: the highest release tag in the history, where the next version counts on from; describe-version.sh: the version make builds, counted from it; app-version.sh: the version About Luthor shows; select-xcode.sh: the Xcode of the major in .xcode-version)
.github/workflows/           CI (ci-swift.yml, shared through frip: make qa, and the package on Linux; ci.yml until that is on main), PR title check, release (on main pushes, and v* tags: a read-only build job, then a publish job
                             with the checksum, provenance attestation and a draft made public last), retry (up to three times, when GitHub had no runner for a job of CI or release; with `.github/scripts/`, shared and managed by frip)
```

Dependencies point inwards: `LuthorStore` and `LuthorViewModels` depend on
`LuthorDomain`; nothing depends on the app.
There are no projections, SQLite or sync modules yet; the reducer's state is
the only read model.
