# Tasks

## 1. Showing Today

- [x] 1.1 View model tests for "From another view", "From Review", "Selected and shown", "Nothing made keeps the view",
  then `reveal(minute:on:of:)` showing Today and selecting the task. Verify `swift test --filter ScheduleFromEntry`.
- [x] 1.2 Update the existing scenarios' tests ("The block is centred", "Another day", the three of "Showing the block of an
  entry") where they now start from another view.

## 2. The popover

- [x] 2.1 `EntryViews`: Today and Tomorrow buttons above the picker, making the block like the picker does. Verify
  `swiftc -parse` and `make architecture`.

## 3. Docs

- [x] 3.1 `docs/guide.md` (the entry's date and calendar icon) and `docs/ui-reference.md` (the popover's buttons); archive
  with `/openspec-archive-change`, tag the tests, `make specs`.
