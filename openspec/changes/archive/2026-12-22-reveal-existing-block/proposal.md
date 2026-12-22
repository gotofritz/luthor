# Proposal

## Why

Clicking the date of an entry that has no block now makes one and shows it (`reveal-entry-block`). An entry that already has
a block shows its day and times as plain text, so there is no way to jump from the entry to its block on the grid, which
may be on another day or off screen. The same click should work for existing blocks.

## What Changes

- The day, start and length shown before an entry **that has a block**, ticked or not, become a control: clicking it shows the
  block's day and scrolls the hour grid so the middle of the block is at the middle of the grid. Nothing is written.
- A ticked entry with no block (an old one, or one logged with no times) still shows its date as text.
- No change for entries with no block: their date still makes a block.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `entries-and-steps`: "Scheduling from an entry" no longer says an entry with a block shows its date as text only; a new
  requirement, "Showing the block of an entry".

## Impact

- `Sources/LuthorViewModels/LibraryViewModel+BlockEntries.swift` (a `showBlock(of:in:)` and its guard, reusing the reveal request),
  `App/Luthor/EntryViews.swift`, `docs/guide.md`, `docs/ui-reference.md`. No event or log change.
