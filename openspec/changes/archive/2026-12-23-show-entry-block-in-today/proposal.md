# Proposal

## Why

Two things go wrong with the date of an entry, found in use from the Projects view:

- Clicking the date (and times) of an entry that has a block, or choosing a day from its calendar icon, changes the day the
  plan shows and asks the hour grid to scroll, but the hour grid is on the Today view. From Projects (or Prios, Calendar,
  Tags) nothing visible happens, so the click looks dead.
- The calendar icon opens a day picker with today already chosen when the entry has no date. Clicking today in it changes
  nothing, so no choice is made and nothing happens: the one day people pick most often cannot be picked.

## What Changes

- Showing the block of an entry (clicking its date and times, or making a block from its date or calendar icon) takes the
  window to the Today view, in Plan mode, on the day of the block, with the grid centred on the block and the task selected,
  so its block is the selected one and its card is the card shown. From the Today view it only changes the day and scroll,
  as now.
- The popover of the calendar icon gets **Today** and **Tomorrow** buttons above the day picker. Each makes the block on that
  day, like choosing it from the picker; Today works while today is the day the picker shows.
- No change to what is written, to undo, or to the log.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `entries-and-steps`: "Scheduling from an entry" (the day picker offers Today and Tomorrow), "The block made for an entry is
  shown" and "Showing the block of an entry" (they also show the Today view and select the task).

## Impact

- `Sources/LuthorViewModels/LibraryViewModel+Entries.swift` (the reveal also shows Today and selects the task),
  `App/Luthor/EntryViews.swift` (the popover), `docs/guide.md`, `docs/ui-reference.md`. No event or log change.
