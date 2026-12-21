# Tasks

## 1. The Task Done button

- [ ] 1.1 Tests (view model) for "Done from the card", "A repeating task" and "A completed task", then `CardDone` and the
  view model action. Verify `swift test --filter CardDone`.
- [ ] 1.2 Replace the Add Tasks button of `CardViews` with the Task Done button (nothing for a completed task). Verify
  `make architecture` and that no other view lost Add Tasks (context menu, project column).

## 2. Docs

- [ ] 2.1 Update `docs/guide.md` (Cards and the Add Tasks entry), `docs/ui-reference.md` (3.5.2) and `README.md` if it says the card has
  Add Tasks. Archive the change with `/openspec-archive-change` and check `make specs`.
