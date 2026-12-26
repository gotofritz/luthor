# Proposal

## Why

A task with the One day (someday) priority cannot be added to Today's plan: it is not offered as a candidate, and
planning it from a card, a menu or the Prios list is refused until the user gives it another priority by hand. Pulling
a One day task into a day is a decision to do it, so the app should take the priority off for the user instead of
making them do it first.

Separately, the Do Today entry of a task's context menu can only plan for today. The same change turns it into a
submenu of the coming days, so a task can be planned for tomorrow or later in a click.

## What Changes

- Planning a someday task for a day (Plan, moving it to a day from its card, clicking the date of one of its entries) first
  promotes it to no priority, then plans it. Both happen in one command, so one Undo takes both back. The refusal and
  its error go away.
- A someday task is a candidate for a day on the same terms as a task with no priority (clarified, handed out by its
  project), and comes after all the other candidates. A deadline does not move a someday task up.
- Sending a task to someday still takes it off its day and gives it the someday priority; it now shows among the
  candidates, last, instead of leaving them.
- A someday task is still kept out of next actions (projects) until it is promoted.
- **Do Today** in a task's context menu (Projects and Priorities views) becomes a **Do** submenu: Today first, Tomorrow
  next, then each following day by weekday and date, a week from today last. Choosing a day plans the task (or all those
  selected together) for it. Today keeps its time (now or the next gap); another day has none, as before.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `day-planning`: planning a someday task promotes it instead of refusing it; the candidates include someday tasks,
  last; sending to someday no longer removes a task from the candidates.
- `entries-and-steps`: clicking the date of an entry of a someday task promotes and plans it instead of refusing with a message.
- `calendar-view`: the Do submenu of coming days replaces Do Today; doing a task on a later day plans it for that day.
- `due-and-start-dates`: a someday task is no longer excluded from the candidates offered by a deadline; it stays last.

## Impact

- `Sources/LuthorDomain`: `Commands+Planning.swift`, `Commands+PlanEntry.swift`, `Commands+BlockSizing.swift` (the
  three `someday` refusals), `Commands.swift` (`CommandError.someday` removed), `LibraryState+Planning.swift`
  (candidates).
- `Sources/LuthorViewModels/LibraryViewModel+Today.swift` (`doOn`, the days offered) and `App/Luthor/ColumnBrowserView.swift`
  (the submenu).
- Tests that cover the removed or changed scenarios: `DayPlanTests`, `DeadlineRankingTests`, the Today acceptance
  flow, and tests of the refusal.
- Docs: `docs/guide.md` (someday, Today and the Do menu); `docs/event-reference.md` and the event log are unchanged: no new event
  or field.
