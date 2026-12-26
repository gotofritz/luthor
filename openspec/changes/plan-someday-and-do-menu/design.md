# Design

## Context

Three commands refuse a someday task with `CommandError.someday`: `plan` (and so `schedule`) in `Commands+Planning.swift`,
`scheduleFromEntry` in `Commands+PlanEntry.swift` and `moveToDay` in `Commands+BlockSizing.swift`. The candidates in
`LibraryState+Planning.swift` drop someday tasks, and a project's `nextActions` (`ContextState.swift`) leaves them out,
which the candidates read through `actionable`. See proposal.md for why.

## Goals / Non-Goals

**Goals:**
- Planning a someday task works from every place that plans a task, and is one step to undo.
- Today lists someday tasks as candidates, last.

**Non-Goals:**
- No new event or field: promoting is the existing `TaskPrioritized` with no priority, so the frozen format and golden
  log are untouched.
- Next actions of a project keep leaving someday tasks out; only the day's candidates change.
- Adding a task to a day by blocks (`addBlock` of a task) is not changed beyond what the spec already says about
  planning it; if it refuses a someday task today, the apply step checks and follows the same rule.

## Decisions

**Promote inside the planning commands, not in the view model.** The three commands that throw `someday` instead
prepend the `prioritize(taskID:as: nil)` events, like they already prepend `TaskReclaimed` for a delegated task. One
command is one undo step (`LibraryState.undoStep(for:)` reads the state before the command and `TaskPrioritized` has an
inverse), so Undo gives back the day and the someday priority together. Alternative: promote in the view model and plan
second; rejected, two undo steps and the rule would live outside the domain. `CommandError.someday` has no caller left
and is removed (no shim).

**Promote to no priority, not to a chosen one.** The task had no urgency of its own; the user can set one on the card.

**Candidates treat someday as no priority, ranked last.** `PlanRanking.urgency` already puts someday at `Int.max`, so
dropping the `priority != .someday` test from the candidate filter is enough for the order. A project hands out its
tasks through `nextActions`, which skips someday tasks, so the candidate filter cannot reuse `actionable` for them.
Instead it asks whether the project would hand the task out if it had no priority (`ContextState` gets a variant of
`nextActions` that does not skip someday). Alternative: only top-level someday tasks as candidates; rejected, it would
make a someday task's eligibility depend on where it is filed.

**A deadline still does not offer an unclarified someday task.** The candidate filter keeps its someday exclusion on the
`due` branch of `isClarified || due` only, so a clarified someday task is a candidate and an unclarified one is not
pulled out of the Inbox by a deadline. `due-and-start-dates` keeps its scenario, narrowed to unclarified.

**The Do submenu is a view-model list over the existing `schedule(_:on:)`.** The view model gets `doOn(_:day:)`, which
plans each target with `schedule(_:on:)` (so Today keeps the time now or the next gap, and any other day has none), and
`doDays`, the eight days from today for the app to list; `doToday` stays as `doOn` for today. The labels (Today,
Tomorrow, weekday and date) are made in the app from those days; the submenu's own title is "Do" (the request did not
name one). Alternative: a "Pick a day" date picker; rejected, the request is for the coming week listed.

## Risks / Trade-offs

- [Today's candidate list grows with every One day task] → they are last, and the filter (tags, priority, project)
  still narrows them. If it proves too noisy, a switch can hide them later; not part of this change.
- [Send to Someday on Today now leaves the task among the candidates instead of removing it] → follows from the
  requested behaviour; it is last and one click from the plan again. Open for review: if that is unwelcome, the
  alternative is to keep someday tasks out of the candidate list and let them be planned only from Prios, cards and
  menus. That would change only the candidate requirement and its scenarios.
