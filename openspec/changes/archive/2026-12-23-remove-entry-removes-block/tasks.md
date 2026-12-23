# Tasks

## 1. Removing an entry

- [x] 1.1 Domain tests for "Removed with its blocks" and "Removed and undone", then `removeEntry` writing the block removals
  first and the undo of the step. Verify `swift test --filter EntryReducer` and `--filter Undo`.
- [x] 1.2 View model test through the cross of the card (`removeEntry(_:of:)`), one step to undo.

## 2. Docs

- [x] 2.1 `docs/guide.md` (the cross deletes the entry and its blocks), `docs/event-reference.md` if it says what writes
  `EntryRemoved`; archive with `/openspec-archive-change`, tag the tests, `make specs`.
