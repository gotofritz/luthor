# Proposal

## Why

With no stored mode, `drop-task-mode` left a task's card with no way to complete the task: the card's Entries section has
Log Done and (for a task with a repeat rule) Task finished, but a one-off task can only be ticked from its row or menu.
The card's Add Tasks button, on the other hand, is less needed now that entries take the place of sub-tasks.

## What Changes

- The card of an open task has a **Task Done** button where Add Tasks was. It does what the tick of the row does: it
  completes the task, or, for a task with a repeat rule, finishes the occurrence (labelled **Done This Time**).
- The card of a completed task has no such button (it has Reopen).
- Add Tasks leaves the task card. It stays in the context menu of a task and the plus button of a project's column, which is
  where projects are organised.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `cards`: the card of an open task offers Task Done (Done This Time for a repeating task); Add Tasks is no longer a card
  button.

## Impact

- `App/Luthor/CardViews.swift` (the button), a small view model hook for its label, `docs/guide.md` ("Cards", Add Tasks),
  `docs/ui-reference.md` (3.5.2), `openspec/specs/cards/spec.md`. No event or log change.
