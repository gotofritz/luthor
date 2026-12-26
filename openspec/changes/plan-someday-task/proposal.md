# Proposal

## Why

A task with the One day (someday) priority cannot be added to Today's plan: it is not offered as a candidate, and
planning it from a card, a menu or the Prios list is refused until the user gives it another priority by hand. Pulling
a One day task into a day is a decision to do it, so the app should take the priority off for the user instead of
making them do it first.

## What Changes

- Planning a someday task for a day (Plan, moving it to a day from its card, planning from one of its entries) first
  promotes it to no priority, then plans it. Both happen in one command, so one Undo takes both back. The refusal and
  its error go away.
- A someday task is a candidate for a day on the same terms as a task with no priority (clarified, handed out by its
  project), and comes after all the other candidates. A deadline still does not offer an unclarified someday task.
- Sending a task to someday still takes it off its day and gives it the someday priority; it now shows among the
  candidates, last, instead of leaving them.
- A someday task is still kept out of next actions (projects) until it is promoted.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `day-planning`: planning a someday task promotes it instead of refusing it; the candidates include someday tasks,
  last; sending to someday no longer removes a task from the candidates.
- `due-and-start-dates`: the someday exception is narrowed to an unclarified someday task, which a deadline still does not offer.

## Impact

- `Sources/LuthorDomain`: `Commands+Planning.swift`, `Commands+PlanEntry.swift`, `Commands+BlockSizing.swift` (the
  three `someday` refusals), `Commands.swift` (`CommandError.someday` removed), `LibraryState+Planning.swift`
  (candidates).
- Tests that cover the removed or changed scenarios: `DayPlanTests`, `DeadlineRankingTests`, the Today acceptance
  flow, and tests of the refusal.
- Docs: `docs/guide.md` (someday and Today); `docs/event-reference.md` and the event log are unchanged: no new event
  or field.
