## 1. Decide

- [x] 1.1 The user has accepted the approach (questions answered in the thread: only the recurring date goes when the
      planned date is taken off, the rule stays; a done standalone task becomes the first ticked entry, an open one adds
      none; skipping plans the next occurrence too)
- [x] 1.2 The user accepts the delta spec as reworded for `merge-steps-into-multiple`

## 2. Build, test first (after `merge-steps-into-multiple` is applied)

- [x] 2.1 Reproduce #319: a failing test for a standalone task converted to multiple, given a repeat, planned for today
      and ticked done, then find why it did not take the repeating path
- [x] 2.2 One failing test for each new or changed scenario, carrying `.scenario("repeating-tasks", "<name>")`; the three
      tests that cover the scenarios modified here (`aPlannedTaskKeepsItsBlocksTicked`, `aLeftoverIsCleared`,
      `aLaterDayStays`) change with them
- [x] 2.3 Plan the task for the date of its next entry in `moveOn`, for finishing and skipping; tick only the block that
      is the occurrence's own
- [x] 2.4 Take the recurring date off with the planned date
- [x] 2.5 Make the first History entry when a standalone task is converted

## 3. Docs and archive

- [x] 3.1 Update `docs/guide.md` ("Repeating tasks") and `docs/event-reference.md` ("Repeating tasks")
- [x] 3.2 Archive the change (`/openspec-archive-change`) in the PR that builds it
