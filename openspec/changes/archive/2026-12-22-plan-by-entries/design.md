# Design

## Context

`drop-task-mode` (#330) hides Planned for, makes a planned task carry an unticked dated entry, and keeps both in step with
`syncPlanEntry`, run after each planning command. The stored day (`TaskScheduled`, `TaskUnscheduled`, `scheduledDates`) is
still what Today, its manual order, leftovers, the review, the calendar and Waiting for read, in about fifteen places in
`LibraryState+Planning` and the commands. See proposal.md - Why, and #330's design, decision 13.

## Goals / Non-Goals

**Goals:**
- One source for "when is this task planned": the entries and blocks.
- What the user sees stays the same, apart from a task with several dated entries being on each of their days.
- Every old log replays to the same plan.

**Non-Goals:**
- Changing the order of a day (`DayPlanOrdered` keeps naming tasks of a day) or the hour grid.
- Removing `TaskScheduled` from the event format: it is frozen, so it stays a known event.

## Decisions

**1. The plan is derived, as the outcome and the box of a task are.** A task is on a day when it has an unticked entry
dated that day or an open block that day. `LibraryState` keeps an index from day to tasks, updated when an entry, a block
or a task's state changes, so reading a day's plan stays as cheap as now (the speed of capture is a feature, see AGENTS.md).
`scheduledDate(of:)` becomes `plannedDate(of:)`, the earliest day the task is on, for the readers that want one (the card of a
completed task, the export, the leftovers' "left over from"); the readers that want a day ask `isOn(_:day:)`. A new line in the
AGENTS.md invariants says it: "Derived, never stored: ... a task's planned days".

**2. Old events replay as ignored for the plan.** `TaskScheduled` and `TaskUnscheduled` change no plan. They keep filling
`reviewRecords.plannedDays` for tasks completed before this change, so an old review still says what was done on its day;
for a task completed after it, the day is the one it was on when `TaskCompleted` was applied, read from its entries, so
no event field is added. The migration of #330 has given every task planned at that time its entry, so no plan is lost.
*Alternative: keep reading `TaskScheduled` for tasks with no dated entry.* Rejected: it is two sources again.

**3. Planning writes entries.** One command, `putOnDay(taskID:day:from:)`, is what `schedule`, `unschedule`, `plan`,
`moveToDay`, the review's defer and Today's Add to Plan call. It gives the entry that puts the task on the day it leaves
(or the first unticked entry with no block that is not dated the day, else a new dash) the new date. A task with a repeat
rule uses its next entry, as now. Taking a task off a day clears the date of that entry, or removes the dash made for the
plan. Delegating takes the task off all its days; the open entries keep their text.

**4. Several dated entries put a task on several days.** Today shows the task in each of those days' plans, its blocks
as now. Deferring from a day moves the entry dated that day; the others stay. The leftovers of earlier days list a task once
for each earlier day it still has an unticked entry on, oldest first.

**5. #330's second function goes.** `syncPlanEntry` and the "plan and its entry stay in step" requirement are deleted, and
the requirement "A planned day is an entry" is replaced by "A task is on a day". Scheduling from an entry's date (#330)
stays and now needs no plan call: giving the entry the date is the plan.

**6. The Deadline is independent of a repeat (confirmed with the user).** A deadline is the external date a task must be done
by, and a repeat is the user's own way of meeting it, so neither follows the other. `syncDue` is deleted, so no command
writes `TaskDueSet` for a repeat, and `advanceOccurrence`, `skipOccurrence` and `addBlock` leave the due date alone. A repeat
set on a task dates its first entry by the day the task is planned for (its plan entry becomes the next entry) or the
first date the rule gives after today; the next ones are dated by the rule from the previous entry's date, counted from the
day done for a rule that says so. `RepeatRule.nextDue` is unchanged: it works on a date, and is called with an entry's date for
a task and a due date for a project, which is still copied when completed. A task that had a repeat and a due date keeps
both, and the due date no longer moves: in #330's migration no due date is synced, and the existing ones stay as they are.
*Alternative: keep the due date following the next entry for repeats.* Rejected by the user: it mixes the two kinds of date.

**7. Every entry with no block is a stretch on the grid.** `DayPlan.layout` draws an estimate-long stretch only for a
planned task with no block that day, so a task with ticked blocks and an entry still to do draws nothing for it, and (being
planned) is no candidate, which is what the user met on a task with three entries today (#330 follow-up). With the plan
derived from entries, the layout draws one stretch for each unticked entry dated the day that has no block, next to the
task's blocks; a block made for the entry (a click on its date, `entry-date-makes-block` in #330) takes its place. The
candidates rule needs no change of its own: a task with such an entry is on the day, so it is in the plan.
*Alternative: keep the task a candidate while it has such an entry.* Rejected: a patch on the per-task model that this
change removes.

## Risks / Trade-offs

- [A path that wrote `TaskScheduled` and is missed leaves a task on no day] → delete the event's writers, so the
  compiler finds each call, and an architecture check that no command writes it.
- [Reading a day's plan walks entries] → the index; a performance test on the synthetic five-year log (`make bench`) must stay
  within its budget.
- [A completed task has no entry for the day it was planned for] → the record described in decision 2.
- [A repeating task's Deadline, which used to move on with each occurrence, now stays and can be left in the past] → the Deadline
  ranks the candidates as an overdue date does today, and the guide says so; it is the user's to move or clear.
- [A task with a dash from the migration and one planned by hand again gets two entries] → decision 3 reuses the first free
  entry, and a test replays the plan commands in sequence and checks the entries.

## Migration Plan

None beyond #330's: its script has given every planned task its dash. This change appends nothing; the snapshot cache is
rebuilt. Rollback is a revert of the code, after which `TaskScheduled` is the plan again but the events written meanwhile
are entries, so the plan of those days would be missing: rollback is only safe before the user has planned anything new, as
with every format-adjacent change here.
