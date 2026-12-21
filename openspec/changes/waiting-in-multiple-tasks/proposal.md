# Proposal

## Why

A task that is waiting for someone is no longer one piece of work done once: the user starts something, it waits on
someone, it comes back, the user deals with it. That is a Multiple task, whose history is its list of entries. Today
Wait for… and Stop Waiting leave the task Standalone and write dated lines into **Additional info** (notes), so
making such a task Multiple afterwards shows no entry for the wait, and "stopped waiting" still lands in the notes.
The context menu of a waiting task also offers both Wait for… and Stop Waiting, and the first makes no sense there.

## What Changes

- Wait for… makes the task **Multiple** if it is not already, and adds an ordinary entry, ticked, on the day it was
  handed over, with no minutes: "waiting for Sam". Nothing is written to the notes.
- Stop Waiting, and planning a waiting task (which ends the wait), make the task Multiple too if it is not (a waiting task is
  Multiple already, unless it was made Standalone while it waited), and add a ticked entry for that day: "stopped waiting for Sam".
- The mode change and the entry are one step to Undo, with the delegation.
- The context menu of a task shows Wait for… only while the task is not waiting, and Stop Waiting only while it is.
  (Handing a waiting task to someone else is Stop Waiting, then Wait for….)
- Because the entries are ticked on that day, a task handed over or taken back shows in the Done column of that day's
  review (as any Multiple task with an entry ticked that day does).
- Existing notes "… waiting for …" stay as they are.

## Capabilities

### New Capabilities

### Modified Capabilities
- `day-planning`: "Waiting for someone" makes the task multiple and records the wait as entries instead of notes; the
  menu offers the one of Wait for… and Stop Waiting that applies.

## Impact

- `Commands.delegate` and `Commands.reclaim` (`Sources/LuthorDomain/Commands+Planning.swift`): set the mode, add the
  entry; the same for the reclaim planning does through `endingWait`.
- `WaitMenuItems` in `App/Luthor/TodayView.swift`, with a small view-model function that says which of the two to show.
- Tests that expect the waiting notes (`PlanningCommandTests`, `TodayFlowTests`, undo tests).
- `docs/guide.md` ("Deciding", "Cards", the review), the spec. No event, no field and no replay change: the log
  format is untouched.
