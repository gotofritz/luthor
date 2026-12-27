# AGENTS.md

Read these first. They apply here, and frip manages them: don't edit them in this
repository.

@.agents/rules/common.md
@.agents/rules/tdd.md
@.agents/rules/openspec.md
@.agents/rules/swift.md

## What this is

A personal task system built around the ALPEN daily-planning method, with OmniFocus as a
reference: a local-first, event-sourced Swift app for Mac (iOS later). One user, built to last.

- Never losing the user's data comes first. Speed of capture and interaction is a feature.
- Task execution only. Notes live in Joplin: no note-taking features.
- One user on one Mac: never cater for older builds (no version markers, guards or
  compatibility shims), and don't ask whether to. Old **logs** must always replay.
- A **context** is a separate set of tasks, projects and tags, such as Work. A **view** is a
  screen on the navigation rail, such as Today.

## Where to look

Read only what your change touches:

- `openspec/specs/<area>/spec.md`: what the app does
- `docs/code-map.md`: what each file holds. It is long: search it
- `docs/event-reference.md`: what each event means. `docs/log-format.md`: the log's files and lines
- `docs/guide.md`: the user guide. `docs/ui-reference.md`: the name of every part of the window;
  use those names
- `docs/plans/20261207_product_and_architecture.md`: the reasons behind the architecture

## Architecture

```
Sources/LuthorDomain/       events, commands, reducers, the rules of planning; imports nothing
Sources/LuthorStore/        the append-only event log, backups, compaction, configuration
Sources/LuthorViewModels/   @Observable view models; no SwiftUI
App/                        the SwiftUI app: thin views
Tests/                      a target for each module, LuthorAcceptanceTests, LuthorPerformanceTests
```

```
user action   → command → new events → append to log → reduce → view model → view
other devices → merge into log → replay → view model → view
```

Dependencies point inwards, and `make architecture` checks them. Macs sync through a Dropbox
folder of event files. There is no SQLite and no Dropbox API code yet.

### Event-sourcing rules

- **The log is the truth.** Events are appended, never edited or deleted. Anything else, such as
  the saved state or a future SQLite, can be thrown away and built again from the log.
- **The format is frozen.** Never rename a field, change its meaning or remove a type: add a type
  or an optional field. `docs/log-format.md` says how to add one, and what a breaking change needs.
- **Replay is deterministic.** The same events in any order of arrival give the same state.
  Reducers and commands do no I/O and read no clock, ID or randomness: those are injected.
- **A task has no planned day of its own.** It is on the days of its unticked entries and open
  blocks. No command writes `TaskUnscheduled`, and only the import writes `TaskScheduled`.
- **A device appends only to its own file**, and never changes another's.
- A change that could lose or corrupt the log needs a test that the log survives it.
- Files the store writes are private: write them through `PrivateFiles`, and test the mode.

Before merging a change to the architecture, boundaries or core patterns, update this section and
the architecture plan.

## Scenarios and tests

- A test names the scenario it covers with a trait: `.scenario("<area>", "<scenario name>")`.
  `make specs` (part of `make lint`) fails on a scenario with no test, and on a trait that names
  none. It needs `npm install -g @fission-ai/openspec@2.4.1`, and does not check
  `openspec/changes/`: add the traits in the PR that archives the change.
- Start a feature with its acceptance test, one for each user-visible flow, in
  `Tests/LuthorAcceptanceTests`. It stays red on the branch until the feature is done.
- Reducers get most of the tests: given events, expect state.
- No snapshot or UI tests.

## Documents a PR keeps current

- `docs/guide.md`, and `README.md` where it covers the same thing: any change the user sees
- `docs/ui-reference.md` and its figures: a visible part added, removed, renamed or moved. You
  can't run the app, so ask for a screenshot, and replace real tasks with made-up ones
- `docs/event-reference.md`: any change to an event
- `docs/code-map.md`: a file added, removed or renamed

## Only here

- `make help` lists the targets. Only a Mac can run `make app` and `make qa`; elsewhere, run
  `make tools`, then `make lint` and `make test-linux`.
- Coverage of `Sources/` must be at least 90%.
- A merge to `main` titled `feat`, `fix`, `perf` or with a `!` publishes a release.
- Open work is in GitHub issues; `/next-priority-issue` picks one.
- `docs/plans/` holds plans, named `YYYYMMDD_name_of_plan.md`. A finished one moves to
  `docs/archive/` in the same PR, and the links to it change. `docs/archive/` is history.
- frip manages `mk/`, `infra/` except `main.tf` and `imports.tf`, and the workflows `pr-title.yml`,
  `retry.yml` and `terraform.yml`: don't edit them here.
- The repository's settings are in `infra/main.tf` (Terraform): change them there, not on GitHub.
