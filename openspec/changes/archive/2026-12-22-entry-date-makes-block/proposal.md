# Proposal

## Why

`drop-task-mode` made a dated entry the way to plan a task, but using it on a real task shows three gaps. On a task with
three entries dated today, two ticked (each with its block on the grid) and one not ticked and with no block:

- Clicking the date of the third entry does nothing, because the task is already planned for today. It should put a block on
  the day for that entry.
- "Add Another Block" always takes the first entry with no block, so with two such entries there is no way to say which one
  a block is for.
- A date that is already there cannot be changed from the list: the calendar icon appears only when there is no date.

## What Changes

- **Clicking the date of an entry that is not ticked and has no block puts a block for that entry on that day**, in the first
  gap (from now on today, else from the start of the day), as long as the task's estimate, and plans the task for the day if it
  is not. This also holds when the task is planned for the day already. The block belongs to that entry, whichever entries
  come before it, so it is how a block is given to a chosen entry.
- **Every such entry, dated or not, has a calendar icon** beside its date. Choosing a day from it does the same as clicking
  the date on that day: the entry has the day, the task is planned for it, and the entry gets its block there. This is how
  a date is changed from the list. (A ticked entry and an entry that has a block show their date as text, as before.)
- Out of scope: the task is not among today's candidates and the entry has no stretch on the grid, because the day counts a
  task with ticked blocks as planned. That follows from the stored planned day, which `plan-by-entries` (#331) removes: it
  gives every unticked entry dated a day a stretch of its own and makes a task a candidate only when it has none. Showing
  done tasks in the candidates list is #332.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `entries-and-steps`: "Scheduling from an entry" puts a block for the entry on the day, also when the task is planned for
  it, and every unticked entry without a block has the calendar icon.

## Impact

- `Sources/LuthorDomain` (`Commands+PlanEntry.swift`, `Commands+Blocks.swift`),
  `Sources/LuthorViewModels` (`LibraryViewModel+Entries.swift`, a shared first-gap helper), `App/Luthor/EntryViews.swift`,
  `docs/guide.md`, `docs/ui-reference.md`, the two specs. No event or log change.
