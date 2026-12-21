# Tasks

## 1. A block for the entry

- [ ] 1.1 Domain tests for "Clicking a date", "Already planned that day", "A chosen entry" and "No room", then `addBlock` with an
  optional entry and `scheduleFromEntry` with the hours of the block. Verify `swift test --filter PlanEntry`.
- [ ] 1.2 View model tests, then `scheduleFromEntry(_:of:on:)` finding the first gap on the entry's day (shared with
  Add Another Block, leaving the task's own stretch out). Verify `swift test --filter LibraryViewModelsTests`.
- [ ] 1.3 `EntryViews`: the calendar icon beside the date of every unticked entry without a block ("Changing a date",
  "An entry with no date"). Verify `swiftc -parse` and `make architecture`.

## 2. The candidates

- [ ] 2.1 Domain test for "Work still to do" and "Already planned", then `LibraryState.plan`. Verify
  `swift test --filter Planning`.

## 3. Docs

- [ ] 3.1 Update `docs/guide.md` (Entries, Today's candidates), `docs/ui-reference.md` (the entry's date and calendar icon),
  archive the change with `/openspec-archive-change`, tag the tests and check `make specs`.
