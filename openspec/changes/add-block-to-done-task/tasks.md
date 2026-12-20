## 1. Decide

- [x] 1.1 The user chose this flow (convert to multiple, tick an entry for the done block, reopen, add an unticked
      entry and block) in the thread, to be built in the same PR as `series-planned-date`
- [ ] 1.2 The user accepts this proposal

## 2. Build, test first

- [ ] 2.1 A failing test for each new or changed scenario, carrying `.scenario("day-calendar", "<name>")` or
      `.scenario("repeating-tasks", "<name>")`, and one for the command's undo (a case in "every command round-trips")
- [ ] 2.2 `setMode` refuses a task that is not open again; the test that made a done task's first entry through it moves
      to the new command
- [ ] 2.3 The command that converts, makes the entry, reopens and adds the entry and block as one step
- [ ] 2.4 `canAddAnotherBlock` and `addAnotherBlock` in the view model, with the menu items on a done block and on a
      done row with no block
- [ ] 2.5 An acceptance flow: a done standalone task, Add Another Block, a relaunch keeps it

## 3. Docs and archive

- [ ] 3.1 Update `docs/guide.md` (Add Another Block) and `docs/event-reference.md` ("Repeating tasks")
- [ ] 3.2 Archive the change (`/openspec-archive-change`) in this PR before it is marked ready
