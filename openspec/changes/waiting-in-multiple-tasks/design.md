# Design

## Context

`delegate` and `reclaim` end with `appendNote`, which adds a bullet to the task's notes. A Multiple task's list of
entries is where the task's history goes (`TaskMode.multiple`, `EntrySet`). An entry with `isDone == nil` is plain
information (no tick); `addEntry` already accepts one. Entries that carry a day take part in the dates of a repeating
task (`syncDue`, `nextEntry`), and entries not ticked are taken by blocks (`Commands+Blocks.swift`) and splits.

## Goals / Non-Goals

**Goals:**
- A wait on a Multiple task is visible in its Entries list, in the same wording as the note.
- The menu offers only the choice that applies.

**Non-Goals:**
- No new event or field. No change to the Waiting for list, follow-up dates or the delegation itself.
- No back-filling: notes already written stay notes, and a mode change still never rewrites the list.

## Decisions

- **Plain entry with the date in the text**, not a dated entry. A dated, unticked entry would be read as the next
  occurrence of a repeating task and drag its due date (`syncDue`), and a ticked one would count as work done in the
  daily review. Text only is inert, and matches the notes line for line.
- **The mode decides, at the time of the command**: `delegate` and `reclaim` read the task's mode from the state they
  already hold. Standalone writes the note, Multiple the entry. A task made Multiple while waiting has its old note and
  gets an entry for "stopped waiting" later; that is consistent with "changing the mode never changes the list".
- **Blocks and splits take only `isDone == false`**: `Commands+Blocks.swift` takes `isDone != true` today, so a plain
  entry would be picked for a new block. Entries added in a Multiple task start unticked (`false`), so only
  tickless entries are affected, and those are information by definition.
- **Menu logic in the view model**: `isWaiting` exists; the menu shows `Wait for…` when it is false and `Stop Waiting`
  when true. A one-line function on the view model returns which, so a test can cover it without SwiftUI.
- Alternatives: write the wait as an entry for every task (rejected: a standalone task shows no list); convert existing
  notes on mode change (rejected: breaks "the mode never changes the list").

## Risks / Trade-offs

- [A plain entry in a Multiple task has no tick box in the UI, unlike its neighbours] → it reads as history, which it
  is; the guide says so.
- [Handing a waiting task to a different person now takes two steps] → asked for; the spec's "someone else replaces the
  first" stays true of the command, which the app no longer offers directly.
