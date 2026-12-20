# Tasks

## 1. Decide

- [x] 1.1 The user has accepted the proposal (no open questions; migration of the existing log asked for)

## 2. Mode and log, test first

- [ ] 2.1 A failing test (replay, golden log) that `steps`, `series` and `multiple` all read as multiple, then `TaskMode`
      with two cases, `mode(of:)`, `isSeries` and the writes; the golden log gets one `multiple` line and the
      golden state and the YAML export say `multiple`; verified by the golden-log test and the export round trip
- [ ] 2.2 Raise `StateSnapshotFile.revision`; verified by the snapshot test that rejects an older revision

- [ ] 2.3 The one-off migration, test first: a log with repeating tasks with and without the entry, after the run each has
      one and no more, a second run writes nothing, and the backup exists and equals the log before; a throwaway
      executable target or script whose code-map line is in AGENTS.md; run by the user on their log, then deleted

## 3. Behaviour, test first

- [ ] 3.1 One failing test for each changed scenario in the delta specs, carrying `.scenario(...)`; the Steps and Series
      flows in `Tests/` merge
- [ ] 3.2a A block and its entry share their tick, day and start in both directions; a repeating task holds its next
      occurrence as an unticked dated entry, made when the repeat is set and on each finish, and its due date follows it
- [ ] 3.2 Setting a repeat keeps the mode; `setMode` to standalone stops it (`Commands+Repeat`, `Commands+Entries`)
- [ ] 3.3 `complete` on a multiple task logs an occurrence; `finish` and `dropOpenSteps` drop the entries not ticked
      in every multiple task (`Commands`, `Commands+Completion`)
- [ ] 3.4 A block tick is Done for now; remove the default outcome of the last step; `confirmBlock` as decided
      (`Commands+StepBlocks`)
- [ ] 3.5 Split any task with no repeat rule (`Commands+Split`); the text "New entry" for a new entry (`Commands+Blocks`)
- [ ] 3.6 `canAddAnotherBlock` offers a standalone task a new block when it has no open block (`LibraryViewModel+Blocks`)
- [ ] 3.7 Bulk edit and the Mode filter with two modes (`BulkEdit`, `LibraryViewModel+Filter`)

## 4. App

- [ ] 4.1 The mode picker, the bulk card, the Mode filter and the menus say Multiple; the row tick is the square for
      every multiple task (`EntryViews`, `BulkCardViews`, `FilterBarViews`, `PlanRowView`, `DoneViews`, `RepeatViews`)

## 5. Docs and archive

- [ ] 5.1 Update `docs/guide.md`, `docs/event-reference.md`, `docs/ui-reference.md` (text; ask the user for new
      screenshots), `README.md` and the AGENTS.md code map
- [ ] 5.2 Reword the Purpose of `entries-and-steps` and `repeating-tasks` (a delta cannot change it) and the other
      places that say steps or series as a mode
- [ ] 5.3 Archive the change (`/openspec-archive-change`) in the PR that builds it; then rename the scenario names and the
      capability folder in one mechanical commit, and rewrite `series-planned-date` against the new specs
