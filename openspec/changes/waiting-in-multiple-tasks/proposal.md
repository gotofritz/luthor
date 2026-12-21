# Proposal

## Why

A task that is Multiple keeps its history as **entries**, not as notes. Today, handing such a task to someone
(Wait for…) and taking it back (Stop Waiting, or planning it) still write the dated lines "waiting for Sam" and
"stopped waiting for Sam" into **Additional info**, so the wait never shows in the Entries list where the rest of the
task's history is. Separately, the context menu of a task that is waiting offers both Wait for… and Stop Waiting; the
first makes no sense there.

## What Changes

- Wait for… and Stop Waiting (and planning a waiting task, which ends the wait) on a **Multiple** task add a plain
  entry, "2026-12-11 waiting for Sam" / "2026-12-11 stopped waiting for Sam", at the end of its Entries list, instead of
  a note. A plain entry has no tick, no day and no minutes: the date is part of its text, as it is in the notes.
- A **Standalone** task keeps getting the notes it gets today.
- Changing a task's mode writes nothing to its list (as now): a standalone task that was already waiting keeps its
  "waiting for Sam" note when it is made Multiple, and the entry for "stopped waiting" is written when the wait ends.
- A new block, and Split into steps, never take an entry with no tick box, so a "waiting for" entry is never turned
  into a block by mistake.
- The context menu of a task shows Wait for… only while the task is not waiting, and Stop Waiting only while it is.
  (Handing a waiting task to someone else is Stop Waiting, then Wait for….)

## Capabilities

### New Capabilities

### Modified Capabilities
- `day-planning`: "Waiting for someone" records its note as an entry on a Multiple task; the menu offers the one of
  Wait for… and Stop Waiting that applies.
- `entries-and-steps`: a block and a split take only an entry that has a tick box.

## Impact

- `Commands.delegate` and `Commands.reclaim` (`Sources/LuthorDomain/Commands+Planning.swift`): note or entry by mode;
  Undo of both still takes the line back with the change.
- `Commands+Blocks.swift`, `Commands+Split.swift`: the entry a block or split takes.
- `WaitMenuItems` in `App/Luthor/TodayView.swift`, with a small view-model function that says which of the two to show.
- `docs/guide.md` ("Deciding", "Cards"), the two specs. No event, no field and no replay change: the log format is untouched.
