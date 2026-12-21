# Design

## Context

`delegate` and `reclaim` end with `appendNote`, which adds a bullet to the task's notes, and leave the mode alone. A
Multiple task keeps its history in entries (`TaskModeSet`, `EntrySet`); `setMode` and `addEntry` exist. An entry that
is ticked and dated is something done that day: it appears in that day's review Done list and adds its minutes (none
here). The dates of a repeating task come from entries not ticked, so a ticked entry never moves them, and a new block
takes only entries not ticked, so it never takes these.

## Goals / Non-Goals

**Goals:**
- A task that waits is Multiple, and its wait and the end of it are entries in its list.
- The menu offers only the choice that applies.

**Non-Goals:**
- No new event or field, no change to the delegation itself, the Waiting for list or follow-up dates.
- No migration: notes already written stay.

## Decisions

- **Make the task Multiple in `delegate` and `reclaim`**, in the same command: `setMode` then `addEntry`, with the
  entry ticked (`isDone: true`), dated with the day the command is given (`since` for a handover, today for the end),
  no start, no minutes. These are ordinary entries, so nothing else (blocks, split, repeat dates, export, duplicate)
  needs to know about them. Both events are inverted by `Undo` already, so the whole step undoes together.
- **Reclaim makes it Multiple as well**, so an entry is never written to a Standalone task, where the list is not
  shown (a waiting task is Multiple, unless it was made Standalone while it waited). No migration: none is waiting now.
- **Ticked, not plain or unticked**: an unticked entry would be taken by the next block of the task and, on a repeating
  task, would date it; an entry with no tick is the odd shape the user does not want. Ticked reads as "done: handed
  over", and "done: took it back".
- **Same text as the notes had** ("waiting for Sam"), without the date in the text: the entry shows its own day.
- **Menu logic in the view model**: `isWaiting` exists; a one-line function returns which of the two to show, so a test
  covers it without SwiftUI.
- Alternatives: keep the notes on a Standalone task and write entries only on a Multiple one (rejected: waiting is
  what makes it Multiple); a plain entry with no tick (rejected: not wanted); convert old notes into entries
  (rejected: nothing in the list is rewritten after the fact).

## Risks / Trade-offs

- [The review's Done column lists a task on the day it is handed over or taken back, though it is not finished] →
  accepted; it records that something was done that day. If it proves noisy, a later change can tell these entries
  apart.
- [Handing a waiting task to a different person takes two steps] → asked for; `delegate` itself still replaces the
  first person, but the app no longer offers it.
- [A task made Multiple by waiting stays Multiple after the wait] → intended; Stop Being Multiple undoes it, as for any
  Multiple task, and its entries stay.
