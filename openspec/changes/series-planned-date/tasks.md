## 1. Decide

- [ ] 1.1 The user answers the open questions in `proposal.md` and accepts or edits the delta spec

## 2. Build, test first

- [ ] 2.1 Reproduce #319: a failing test for a standalone task converted to a series, given a repeat, planned for today
      and ticked done, then find why it did not take the series path
- [ ] 2.2 One failing test for each new or changed scenario, carrying `.scenario("repeating-tasks", "<name>")`; the three
      tests that cover the scenarios modified here (`aPlannedTaskKeepsItsBlocksTicked`, `aLeftoverIsCleared`,
      `aLaterDayStays`) change with them
- [ ] 2.3 Plan the series for its next occurrence in `moveOn`, for finishing and skipping
- [ ] 2.4 Take the recurring date off with the planned date
- [ ] 2.5 Make the first History entry when a standalone task is converted

## 3. Docs and archive

- [ ] 3.1 Update `docs/guide.md` ("Repeating tasks") and `docs/event-reference.md` ("Repeating tasks")
- [ ] 3.2 Archive the change (`/openspec-archive-change`) in the PR that builds it
