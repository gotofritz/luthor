# Design

## Context

`Commands.scheduleFromEntry` moves the entry to the day and then calls `moveToDay`, which plans the task and writes nothing
if it is planned for the day already. A task is "planned" for a day (`LibraryState.plan`) when it is scheduled for it or has
any block on it, ticked or not; planned tasks are never candidates. `DayPlan.layout` draws an estimate-long stretch for a
planned task only when it has no block that day, so a task whose blocks are all ticked draws nothing for an entry still to
do. `stepForNewBlock` always gives a new block the first entry that is not ticked and has no block.

## Goals / Non-Goals

**Goals:** a date click that always ends with a block for that entry; a way to choose the entry a block is for; a way to
change a date; a task with work still to do on a day listed among its candidates.

**Non-Goals:** the done items in the candidates list (#332); changing "Add Another Block"; any event change.

## Decisions

- **`addBlock` takes an optional entry**, used instead of the first free one when it is free (not ticked, no block); the
  date and start of the entry follow the block, as for any block. `scheduleFromEntry` gains the hours of the block: it moves
  the entry, plans the task for the day (`moveToDay`, taking open blocks of another day along, as now) and adds the block
  for that entry. It still writes nothing for a ticked entry or an entry that has a block.
- **The view model finds the gap**, as Add Another Block does, on the day of the entry, not only the day shown: the shared
  helper lays out the plan of that day, leaves the task's own estimate stretch out (the block replaces it) and takes the first
  room from now (today) or the day start. A day with no room writes nothing.
- **One calendar icon for every unticked entry without a block**, whether it has a date or not: choosing a day is the same
  command as clicking the date. A date is therefore always a plan for a day with a block, never a bare label; a bare
  label is what a ticked entry or one with a block shows. The alternative, a second control that changes the date and
  nothing else, was rejected: it would leave an entry dated a day it is not planned for, which the plan does not show.
- **A task with an entry still to do is a candidate** when it is planned only through ticked blocks (none open and no stretch
  of its own): `plan` lists it among both the entries (its done blocks stay on the grid) and the candidates. The existing
  `schedule` from a candidate row already puts a block at the first gap today, for the first free entry, which is the
  entry dated that day when it comes first; for a later day nothing changes.

## Risks / Trade-offs

- A task can be in the plan and among the candidates at once; the candidate row says nothing more than for any task. That is
  the cost of showing the work still to do without a second kind of row.
- Picking a day from the icon always makes a block there. A user who only wants to move a date makes the block and can
  remove it (the entry keeps its date), as for any block.
