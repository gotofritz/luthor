# Tasks

## 1. The day's done tasks

- [ ] 1.1 Tests for "Completed that day", "A ticked block", "Another day" and "Nothing done", then the done tasks of the day
  in the plan or the view model (`doneItems`). Verify `swift test --filter DoneItems`.
- [ ] 1.2 Tests for "Hidden" and "Kept", then `showDoneItems` and its device callback. Verify `swift test --filter DoneItems`.

## 2. The list

- [ ] 2.1 `TodayView`: the Done section with `PlanRow` kind `.done`; `ListSortHeader`: the Show done items tick. Verify
  `swiftc -parse` and `make architecture`.
- [ ] 2.2 Tests for "From the grid" and "From the list" (a scroll request that only an outside selection makes), then the
  scroll in `TodayView`. Verify `swiftc -parse`.

## 3. Docs

- [ ] 3.1 `docs/guide.md` (Today), `docs/ui-reference.md` (the candidates column), the AGENTS.md code map if a file is added;
  archive with `/openspec-archive-change`, tag the tests, `make specs`.
