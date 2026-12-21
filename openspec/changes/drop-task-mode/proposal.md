# Proposal

## Why

A task has a stored mode, standalone or multiple, and almost every rule about completing, ticking, blocking and
reviewing a task branches on it. The user's own list is mostly multiple tasks, and the distinction is hard to explain:
it needs a picker on the card, a filter, a bulk field, conversions that other features trigger behind the user's back
(Split, Add Another Block, a repeat, and since #328 Wait for…), and two tick shapes whose meaning depends on it. The
mode carries no information the task does not already have: a task with a repeat rule repeats, and a task with entries
has a log. A light model with one switch (does the task repeat?) beats a comprehensive one with two.

## What Changes

- **BREAKING** (to behaviour): there is no mode. A task has a log of entries (any number, from none), blocks, and
  optionally a repeat rule. The Mode picker, the Mode filter, the bulk Mode field, Make Multiple and Stop Being
  Multiple go, and so does every automatic conversion.
- One tick for every task. The tick on a task's row, in a list, on its card, or on a planned task that has no block
  **completes the task**, and for a task with a repeat rule it finishes this occurrence, as a series does today. One
  round shape, with the tooltip Complete, or Done this time for a repeating task. A task with a repeat rule ends with
  Task Finished.
- A tick on a block (a square box, as for a multiple task today) **logs the sitting**: it ticks the block and its entry (making the entry when the block has none)
  with the block's day, start and length, and the task stays open. The block menu offers Done for Now and Finished on
  every block, Finished completing the task as well. Closing the review ticks ended blocks the same way.
- **Log Done**, a new item in a task's menu (and a card button), logs one time the task was done now, with no block, and
  leaves it open. It replaces the square tick for the standing job with no schedule ("do yoga").
- **Schedule from an entry.** The date of an unticked entry that has no block is a button that plans the task for that
  day; an entry with no date shows a calendar icon that asks for a day, gives it to the entry and plans the task for it.
  Clicking an entry's text edits the text alone and leaves its date and times in view (today the whole line becomes the
  text field and the date disappears).
- **Planned for leaves the card.** A task planned for a day has an unticked, undated-by-block entry with that date (a
  dash made for it), and the entry and the plan stay in step both ways. Planning from Today, the calendar or the menu
  still works and writes the entry too. The stored planned day stays for now (Today, the review and the calendar still
  read it), and a follow-up removes it and derives the plan from the entries alone.
- **Start date goes.** It only hid a task from the candidates until a day, and a planned day does that job. A task held
  back becomes a candidate. `TaskDeferUntilSet` replays as ignored.
- **Due date is called Deadline** in the UI, the guide and the specs' user-facing text. The stored name and the event
  stay `due` (a mechanical rename of the wording in the specs follows).
- **The estimate moves under the entries** on a task's card, labelled as the length each block starts with, since that is
  what it now is for a task with entries (a project's estimate stays where it is).
- Blocks are the same for every task: any number, each linked to the first free entry when there is one, and to the
  entry made when it is ticked otherwise. The one-open-block limit and the dash entry made for every new block go. A
  block's length follows the estimate unless it was sized by hand, for every task.
- Add Another Block, Split into entries, Wait for… and Stop Waiting no longer change a mode: they add entries and
  blocks, nothing else.
- A task with a ticked entry is a task you worked on, not a finished one: the review lists it as done for the day
  (as it does today for a multiple task) and the plan keeps it.
- **No change to the event format.** `TaskModeSet` and `TaskDeferUntilSet` stay in the log and replay as ignored, like
  `DayCapacitySet`. A multiple task with no repeat rule becomes a plain task with its entries; its row tick now
  completes it, and Log Done takes the place of the square tick. The text export stops writing `mode` and the start date and
  ignores them when reading.
- **One migration**, appending only, with a backup first: for every open task planned for a day that has no unticked
  entry for it, the dash entry dated that day, so that the plan and its entry agree from the first start.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `entries-and-steps`: the requirement "The mode of a task" is removed; ticking an entry, a block and its entry, Done
  for now and Finished, and splitting speak of tasks, not of a mode; Log Done, Task finished, scheduling from an
  entry's date and editing an entry with its date in view are added.
- `task-completion`: what the tick of a task does, for a task with a repeat rule and for one without.
- `repeating-tasks`: a task that repeats is not "in multiple mode"; the requirements that say so say "a task with a
  repeat rule"; "Converting an open task to multiple adds no entry" goes.
- `blocks`: no limit of one open block; blocks follow the estimate for every task.
- `day-calendar`: finished-block requirements speak of tasks, Add Another Block is offered on any open task and on a
  completed one, and the done task is reopened and takes its done block as an entry.
- `daily-review`: an ended block's outcome is Done for now whatever the task; a task with an entry ticked that day is
  done for the day.
- `day-planning`: Wait for… and Stop Waiting add entries and make no task multiple; a planned day is an entry and the
  two stay in step; a start date no longer holds a task back from the candidates.
- `due-and-start-dates`: the start date goes, and the due date is called Deadline.
- `cards`: the estimate sits directly under the entries of a task, labelled as the length of each block.
- `bulk-edit`: no mode field.
- `search-and-filter`: no mode filter.
- `text-export-import` and `log-compaction`: no mode or start date is carried.
- `repeating-tasks` also: a copied project has no start date to drop.
- `undo-redo`: the finished-occurrence scenario speaks of a task with a repeat rule.

## Impact

- Domain: `TaskMode`, `TaskModeSet` and `TaskItem.mode` become inert (decoded, ignored), `LibraryState.mode(of:)` and
  `isMultiple` go, `Commands.setMode` goes. `Commands.complete`/`finish`/`dropOpenEntries`, `Commands+StepBlocks`,
  `Commands+Blocks` (the one-block limit, the dash entry, `addBlockToCompleted`), `Commands+BlockSizing`,
  `Commands+Planning` (placing a task), `Commands+Split`, `Commands+Repeat`, `Commands.delegate` and `reclaim`,
  `BulkEdit`, `LibraryExport`, `LibraryText`, `LibraryState+Review`, `LibraryState+Tags` (the filter), the compactor.
  A new `Commands.logDone`.
- View models and app: `LibraryViewModel` (`complete`, `tickBlock`, `canAddAnotherBlock`, `stopNow`, `setTimes`,
  `addEntry`, `endsWithTaskFinished`, `mode(of:)`), the mode picker, the entries list, the row tick, the block tick,
  the Repeat menu, the Mode filter and the bulk card.
- State snapshot: `StateSnapshotFile.revision` is raised because `TaskItem` changes shape.
- Start date: `TaskDeferUntilSet` inert, the candidates rule, the project hold-back, `ItemDefaults`-style copies, the card's
  Start row, export and the filter. Planned entry: one `syncPlanEntry` run after each command that changes a planned day
  (`schedule`, `unschedule`, `plan`, `moveToDay`, `delegate`, block commands) and a one-off migration script.
- Tests: the Steps, Series and Standalone flows merge; about 95 mentions in 21 test files change; the golden log keeps
  its `TaskModeSet` lines and `golden-state.yaml` loses its `mode:` lines.
- Docs: `docs/guide.md` ("Cards", "Repeating tasks", the block and review sections), `docs/event-reference.md`
  (`TaskModeSet` and `TaskDeferUntilSet` marked as no longer read), `docs/ui-reference.md`, `README.md`, the AGENTS.md code map.
