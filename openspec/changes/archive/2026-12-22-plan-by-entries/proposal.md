# Proposal

## Why

After `drop-task-mode`, a task planned for a day also holds an unticked entry carrying that day, and the two are kept in
step by a function that runs after every planning command. Two sources of one fact is a standing risk of drift, and the
stored planned day is the last thing the "Planned for" idea still needs. The user's plan lives in the entries; the
deadline is a separate, external date. Removing the stored day leaves one way to say when a task is planned.

## What Changes

- **BREAKING** (to the model, not the log): a task's planned day is derived. A task is **on a day** when it has an unticked
  entry dated that day, or an open block that day. It can be on several days at once (the entries of Monday, Wednesday and
  Friday), which `drop-task-mode` could only approximate.
- Planning from Today, the calendar, the menus and the entry's date all write entries and nothing else: planning a task for
  a day gives the first unticked entry with no block that takes it (moving its date) that day, or makes a dash dated that
  day; deferring moves the entry that put it on the day shown; taking it off the day clears that date, or removes a dash
  made for it.
- `TaskScheduled` and `TaskUnscheduled` are no longer written. They replay as ignored for the current plan, and keep
  feeding only the record of the day a completed task was planned for (the review of old days).
- A completed task's planned day is recorded as the one it had when it was completed, as now, but read from its entries.
- The function that kept the entry and the stored day in step, and the migration's second half, go.
- **The Deadline is independent of a repeat.** It is the external date by which the task must be done ("deliver the proposal",
  "finish the yoga course"); the entries are the user's own way to meet it. Setting a repeat gives a task no Deadline,
  finishing or skipping an occurrence does not move it, and clearing it does not change the repeat. A repeating task's next
  entry is dated by the rule from the previous occurrence, not from a due date. A repeating project still moves its due date.
- No change to what the user sees, except that a task with several dated entries now shows on each of those days, and a
  repeating task's Deadline stays where the user put it.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `day-planning`: planning a task for a day is giving an entry that day; what it means for a task to be on a day.
- `repeating-tasks`: the next entry is dated by the rule and not tied to the Deadline; finishing and skipping leave the
  Deadline alone; the rule counts from the date of the previous occurrence (a project's due date, as now).

## Impact

- Domain: `LibraryState.scheduledDates` and its fifteen readers in `LibraryState+Planning` become a derived index
  (`plannedDate(of:)`, `isOn(_:day:)`); `Commands+Planning`, `Commands+Blocks`, `Commands+BlockSizing`, `Commands+Series`,
  `Commands+NextEntry`, delegation, the review's defer and the calendar counts write entries instead of
  `TaskScheduled`. `syncPlanEntry` from `drop-task-mode` is deleted. `LibraryExport` writes the day from the entry.
- The golden log keeps its `TaskScheduled` lines; `golden-state.yaml` is unchanged if the plan means the same.
- State snapshot: `StateSnapshotFile.revision` is raised.
- Repeats: `Commands+NextEntry` (`syncDue` goes, `advanceOccurrence` stops writing `TaskDueSet`), `Commands+Repeat`,
  `Commands+Series`, `Commands+Blocks` (`addBlock` stops calling `syncDue`), the migration of #330 (no due dates synced).
- Docs: `docs/event-reference.md` (`TaskScheduled` and `TaskUnscheduled` read as ignored for the plan), `docs/guide.md`
  ("Today"), the AGENTS.md code map and the architecture invariants ("Derived, never stored" for the plan).
- Depends on `drop-task-mode` (#330), which adds the entries, the migration and the card without Planned for. This change
  is drafted as a PR stacked on it.
