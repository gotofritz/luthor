# Proposal

## Why

A block and the entry it is for are two views of the same thing (`entries-and-steps`): ticking one ticks the other, moving
one moves the other. Removing is the exception. The cross on an entry's line removes the entry and leaves its block on the
grid, still pointing at an entry that is not there, so the day shows work for something the task no longer lists.

## What Changes

- Removing an entry also removes the blocks that are for it, ticked or not, in the same step. Undo brings the entry and its
  blocks back together.
- Removing a block still leaves the entry (it is the planned date that goes, as now).
- No new event: the removal is one `EntryRemoved` and a `BlockRemoved` for each block of the entry, written together.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `entries-and-steps`: "Entries" (removing one takes its blocks off too).

## Impact

- `Sources/LuthorDomain/Commands+Entries.swift` (`removeEntry` also writes the block removals), its undo in
  `Undo+Structure.swift`, `docs/guide.md`, `docs/event-reference.md` if it describes `EntryRemoved`. No event or log
  change; a log already written is replayed as before (an old block that points at a removed entry is left as it is).
