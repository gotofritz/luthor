# Design

## Context

The task card (`CardViews`) has a header row with the Created line and an Add Tasks button. The tick of a row already does
what the button must do (`LibraryViewModel.complete`: completes, or finishes the occurrence of a task with a repeat rule).

## Goals / Non-Goals

**Goals:** a way to complete a task from its card, in the place Add Tasks had.

**Non-Goals:** removing Add Tasks from the context menu or the project column; changing Task finished or Log Done in the
Entries section; any event change.

## Decisions

- **The button calls the same command as the row tick**, so there is one meaning of "done" for a task. For a repeating task
  the label is Done This Time, as the tick's tooltip is, so the button never promises more than it does (Task finished, in
  the Entries section, is what ends a repeating task).
- **A small view model hook, `CardDone.title(isRepeating:)`**, holds the label so it is tested without the app.
- **Alternative: keep Add Tasks and add the button beside it.** Rejected: the header row is narrow, and the user asked to
  replace it.

## Risks / Trade-offs

- A task with entries not ticked loses them on completion, as with the row tick; Undo brings them back.
