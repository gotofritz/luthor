# Design

## Context

`LibraryViewModel.detail(of:in:)` gives the text shown before an entry (for an entry with a block, the block's day, start and
length). `reveal(minute:on:)` (from `reveal-entry-block`) asks the grid to centre a minute and switches the day.

## Goals / Non-Goals

**Goals:** from an entry with a block, one click to see the block.

**Non-Goals:** selecting or highlighting the block; any write to the log.

## Decisions

- **A view model action `showBlock(of entry, in task)`** finds the entry's block (the first, if several) and calls the same
  reveal as a new block does, so the day switch and the scroll are one code path. It is a no-op for an entry with no block.
- **The detail text is the button** (day, start and length together), as the date is for an entry with no block; the view reads
  `canShowBlock(entry, in:)` to choose a button or plain text.
- **Ticked entries with a ticked block** are included: the block is on the grid as a done block, and finding it is as useful.

## Risks / Trade-offs

- An entry's block on a day in another context's view or on a day far away just changes the day shown, as for a new block.
