# Proposal

## Why

Clicking the date of an entry now puts a block for it on that day (`entry-date-makes-block`), but nothing shows where it
went: the card is in one column and the hour grid in another, the grid may show another day, and the new block may be
off screen. The click should lead the eye to the result.

## What Changes

- After a click on an entry's date, or a day chosen from its calendar icon, has made a block, **the day the block is on is
  the day shown** and **the hour grid scrolls so that the middle of the block is at the middle of the grid**.
- Nothing moves when nothing was made (a ticked entry, an entry that has a block, a day with no room).
- Only the grid's day and scroll change; the view the user is in is not switched.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `entries-and-steps`: a new requirement, "The block made for an entry is shown".

## Impact

- `Sources/LuthorViewModels` (`LibraryViewModel+Entries.swift`, a small reveal request in `DayModel`), `App/Luthor/DayCalendarView.swift`
  (the scroll), `docs/guide.md`. No event or log change.
