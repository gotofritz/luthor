# Developer guide

[CONTRIBUTING.md](../CONTRIBUTING.md) says how to report a problem, and what a pull request needs.
[AGENTS.md](../AGENTS.md) has the architecture, the rules of the event log, and what is easy to break.

## Set up

The app needs a Mac with the Xcode in `.xcode-version`. Once per checkout:

```bash
git clone https://github.com/gotofritz/luthor.git
cd luthor
make setup   # SwiftLint into .tools/, and the format, lint and commit message checks on every commit
pnpm install -g @fission-ai/openspec@2.4.1   # reads the specs in openspec/ (the version CI pins)
```

Then build the app and open it:

```bash
make app
open .build/xcode/Build/Products/Release/Luthor.app
make install   # or put it in /Applications; APP_INSTALL_DIR=~/Applications changes where
```

You can also open `App/Luthor.xcodeproj` in Xcode and run it.

To try the app without touching your own tasks, give it another log. These variables win over the
choice in the app's settings, and work from a shell or Xcode's scheme:

| Variable | What |
|---|---|
| `LUTHOR_LOG` | a single log file |
| `LUTHOR_SYNC_DIR` | a shared folder |
| `LUTHOR_DEVICE_ID` | the name of this device in that folder |

Without a Mac, the package still builds and tests: `make tools`, then `make lint` and
`make test-linux`.

## Layout

```
Sources/LuthorDomain/       events, commands, reducers, the rules of planning; imports nothing
Sources/LuthorStore/        the event log, backups, compaction, configuration
Sources/LuthorViewModels/   view models; no SwiftUI
App/                        the SwiftUI app
Tests/                      a target for each module, and the acceptance and performance tests
openspec/specs/             what the app does, one folder for each area
openspec/changes/           what is planned
infra/                      the repository's settings on GitHub
```

- [code-map.md](code-map.md): what each file holds
- [log-format.md](log-format.md): the log's files and lines
- [event-reference.md](event-reference.md): what each event means
- [ui-reference.md](ui-reference.md): the name of every part of the window

The app is not sandboxed: it reads and writes the log in the folder the user chooses, and a sandbox
would need a permission prompt for that.

## Checks

```bash
make qa         # lint, build, tests with 90% coverage, and the Mac app: what CI runs on the Mac
make test-linux # build and test the package only, without Xcode
make lint-fix   # apply SwiftLint's fixes and swift-format
make specs      # every scenario in openspec/specs has a test that names it
make pins       # what the build depends on is pinned
make bench      # launch and action timings on made-up logs of 1, 3 and 5 years
```

`make help` lists every target. The ones Swift repositories share are in `mk/`, kept in step by
[frip](https://github.com/gotofritz/fripouille).

A test names the scenario it covers with the `.scenario("<area>", "<scenario>")` trait.

## Release

Releases are automatic. When a merge to `main` brings a `feat`, a `fix` or a
`perf` commit since the last release, CI works out the next version from the
Conventional Commit titles, builds the app and publishes it, zipped, in a
GitHub Release (which creates the tag): `feat` bumps the minor version, `fix`
and `perf` the patch, and a `!` after the type (`feat!:`) is a breaking change
and bumps the major version, or the minor one while the major is 0, so 1.0.0
is a choice of yours. `docs`, `test`, `ci`, `chore`, `style`, `build` and
`refactor` merges make no release. The first release is `v0.1.0`. Pushing a
version tag by hand (`git tag v0.1.0 && git push origin v0.1.0`) still
publishes that version instead. `make dist` builds the same zip locally into
`.build/dist/`. The app's About Luthor shows the release version (x.y.z of the tag) and the commit count as its build.

The build is ad-hoc signed, not notarised, which would need an Apple Developer ID ($99 a year).

## Old files

**Upgrading across the rename of views to contexts (2026-12-08).** The event log
format changed, so the log needs migrating once. Quit Luthor on every Mac, run
`scripts/migrate-view-to-context.sh <log folder>` for the log folder (the Dropbox
folder, or `~/.luthor` for the Home Folder), which rewrites each `events*.jsonl` and keeps the
old file next to it as `*.pre-context`, then start the new build.
`scripts/migrate-view-to-context.sh --check <folder>` says whether anything is left to migrate.
Older builds cannot read a migrated log. Backups made before (in `backups/`) are
in the old format. Delete the script once every Mac has run it.

**Upgrading across the plan by entries (2026-12-22).** A task is on the days of its entries, so a log's `TaskScheduled` and
`TaskUnscheduled` lines stay but plan nothing any more. A log written before the end of task modes (2026-12-21) has to be migrated by the
build that made that change first; there is no migration here, and `TaskModeSet` and `TaskDeferUntilSet` lines are still ignored.

**Exported files.** Those from before 2026-12-08 are format 1 and are refused: change `views:` to
`contexts:`, each `view:` to `context:` and `format: 1` to `format: 2`.

## Repository settings

The GitHub settings are Terraform in `infra/`: squash merges only, branches
deleted once merged, secret scanning and push protection, a `main` that changes
only through a pull request whose `Swift checks` and `Conventional Commit title`
checks pass, and no `claude/…` branches. Change a setting there, not on GitHub.

The `Terraform` workflow plans every pull request that touches `infra/`, with the
plan in the run summary, and applies on the merge to `main`. The state is in HCP
Terraform. [infra/README.md](../infra/README.md) has what the workflow needs.

`infra/main.tf` and `infra/imports.tf` are this repository's own. The other files
in `infra/` are shared with other repositories and managed by
[frip](https://github.com/gotofritz/fripouille). The workflow's tokens expire:
`frip setup github --renew` replaces them.

To plan from your machine against the same state, run `terraform login` once, copy
`.env_template` to `.env`, fill it in and `source` it, then run `make infra`. It
applies only if you answer `yes`.
