<p align="center">
  <img src="docs/brand/luthor-icon.png" width="160" alt="Luthor: an alpine peak">
</p>

<h1 align="center">Luthor</h1>

A task system built around the ALPEN daily-planning method, with OmniFocus as
a reference: local-first and event-sourced.
See `docs/guide.md` for how to use it, `docs/ui-reference.md` for the names of the parts of the window, and `AGENTS.md` and `docs/plans/` for
the architecture and roadmap.

## Mac app

```bash
make app
open .build/xcode/Build/Products/Release/Luthor.app
```

Or open `App/Luthor.xcodeproj` in Xcode and run. The app reads and writes
`$LUTHOR_LOG` when it is set (launched from a shell, or from Xcode's scheme),
otherwise `~/.luthor/events.jsonl`, and picks up changes another process
makes to that file. Type and press Return to capture; ↑ and ↓ select a task, ⌘Return
completes it, or click its circle. ⌘Z undoes the last thing you did, as far back as
the session goes, and ⇧⌘Z redoes it (new events at the end of the log; nothing written is edited).

The app shows one context at a time, such as Work or Private, and nothing of
another context leaks into it. The context switcher at the top of the window
switches context (no keyboard shortcut, so it cannot be hit by mistake), creates
and renames contexts; the app reopens on the context last used on that Mac. Task → Move to Context, or Move to Context in a
project's context menu, takes a task or a whole project across.

A narrow rail on the left, icons with their names underneath, picks the view
to look at: Inbox (the tasks in no project, as a list), Today, Calendar, Reviews (the glasses), Projects, Prios or Tags, with
Settings pinned to the bottom (or ⌘,). The rail is filled with the accent colour of the context
shown, so you can tell contexts apart (and the app from other windows) at a glance. Above the main area are the context's name and the view shown, in large type, then a bar with a search box, filter buttons for tags, priority, dates and mode, and the context switcher. The search
and filters narrow the list on screen (Inbox, Projects, Prios, Today's candidates, Calendar, Tags) and are never saved.

Prios lists the priorities Critical, Important, Optional and One day, and No
priority. It picks like any Mac list: click one, shift-click for a range,
⌘-click to add or drop one; each picked priority has a list of its tasks
with their planned or due dates, the most urgent first, ended by a plus button that adds a
task with that priority. Give a task a
priority from its context menu or Task → Priority, and an estimate in
minutes from Estimate. A task stays in the Inbox until it is filed into a project; a task given One day is kept out of next actions
until promoted. The quick-capture syntax does both at once:
`call bank !a 15m`.

Projects nest to any depth and show in Miller columns: the first column lists
the top-level projects (the tasks in no project are in the Inbox), and each project you open adds a column
of its sub-projects and tasks, headed by the project's name. The plus button
at the end of a column starts a task or a project in it, edited on a card in the next column (a task begins with the priority and
estimate of the project it is in, or of the nearest one above it; a top-level project
with the ones set in Settings, none to begin with) and kept with OK; a project is parallel
(every child is active) or sequential (only the first open child is; the rest
are dimmed). The last column is always a card: the task picked or, with none,
the project shown. Drag a project onto another to nest it, or onto the first
column’s + to make it top-level. File a task by dragging it onto a project, or
select it and press ⌥⌘1 to ⌥⌘9 for the first nine projects (Task → Move to
Project). Next actions follow the whole tree: a task is one only if every
project above it lets it be. Complete a project from the toolbar or its
context menu; its sub-projects and open tasks go with it.

Completed and dropped tasks and projects disappear, but the Completed Tasks dropdown in a list header's settings
(All, Past day, Past 3 days, Past week, None) lists them again, dimmed after the open ones (in the Inbox, Projects, Prios and a project of the weekly review; each view keeps its own choice), and Reopen brings one
back. The Future Tasks dropdown beside it (All, 1 day, 1 week, 1 month, None) hides tasks dated further ahead, by the sooner of due and planned date. Click a task and a card opens in the next column; click a project and
its column opens; the pencil on its row swaps that list for the project's card. A card has no edit mode: it
shows the day it was created and every field, and a click on one edits it in
place. The notes are bullet points (web addresses are
clickable), each deletable, with a field to add one without editing. Priority (four icon buttons: storm, drizzle, cloud, moon),
estimate (a logarithmic slider from 5 minutes to a week, "Each block" for a task, under its entries), deadline, repeat and
tags are kept as soon as they are changed.

Today is the morning plan, one per context and day: the plan laid out on the day as in
a calendar (zoom at the top; tasks start at the day start from Settings, 09:00 to begin with; drag candidates onto it, drag blocks to other times; a plus button above it adds a task for the day shown, as one does in Calendar; drag across an empty stretch of the grid to draw a task for that span), and the candidates to pull in, which a toggle switches to Waiting for. Add a task to the plan with ⌘T or its context
menu; it keeps its place in the order you choose (⌥⌘↑ and ⌥⌘↓) and otherwise
follows A before B before C, then project order, each place explained under
the task. Decide on a task in one chord: Defer to Tomorrow (⌘D), Wait for…
(⌘L, with an optional follow-up day), Send to Someday (⌘Y), Drop Task
(⇧⌘⌫); Wait for… is in the context menu of a task in every view (Stop Waiting takes its place while the task waits); the wait is an entry. A delegated task leaves the plan and its totals and waits in Waiting
for until reclaimed or its follow-up day. ⌘[ and ⌘] move to the previous and
next day, ⇧⌘T returns to today (Plan menu). Tasks planned for a day that has
passed and not decided on wait at the top of Today as leftovers; nothing moves
them on by itself.

Tags are `@calls`-style labels that belong to one context. Type them in the Tags
field of a task's card (names separated by commas; a new name creates the
tag), or toggle them in a task's context menu. The Tags view lists the context's
tags, then the tasks that carry the one picked.

The header shows a tip (a motivational quote, say) once a day, to the right of the title; a click hides it
until tomorrow. Settings → Tips turns tips on and off, edits the list and imports tips from a text file (one a line, added or replacing), which cycles when every tip has been
shown. A new library starts with a tip that says so.

A task can have a deadline (the date by which it has to be done), set on its card. A deadline only ranks: the nearer
it is, the nearer the task's rank comes to its own priority, and a far-off one
drops to the bottom, saying so under the task. The day a task is planned for in Today is the date of one of
its entries: click the date of an entry, or pick a day from its calendar icon, to plan the task for it with a block for that entry. A task planned for another day
sits at the bottom of Today's candidates.

A task can repeat, set in the Repeat field of its card or from its context
menu: every N days, weeks, months or years, a weekly one on chosen weekdays,
counted from the due date or from the day it is done (a task with no due date can only count from the day it is done; repeat and due date are independent). A task that repeats is one standing task, not
a copy each time, which always holds its next occurrence as an entry. Finishing one ticks that entry, makes the next by the rule
and moves the due date on; Skip
This One moves the next entry on, Stop Repeating clears the repeat, and Drop Task or Send to Someday end the
repeat. A task with no repeat can still be one with no schedule at all, such as "write a blog post":
it is one of Today's candidates, and Log Done (on its card and in its menu) ticks an entry and takes it off its day.

A task has a list of entries: lines of text, each with an optional tick,
day and minutes spent. Its card shows the list as Entries, with the estimate ("Each block") and the notes (Additional info) below.
A block of the Hour grid and its entry are two views of one thing and are ticked together, and the block is named after both
("john lunch - invite"). There are no modes: ticking a task completes it (a task with a repeat rule finishes an occurrence), and
ticking a block logs the sitting.

A task and a project are the same kind of item: a project is an item that holds others. A project has
the card of a task, with a priority, estimate, deadline, repeat and tags. Add Tasks (in the context menu of a task) makes an item a project and starts a task in it (Turn into Task, in the context menu of an empty project, goes back), keeping
everything set on it. The items in a project can be put in order (Move Up and Move Down in an item's context menu), which a sequential project follows; the header above a list (project columns, Inbox, Prios, Today's candidates, the reviews) sorts it by title, created, due, duration or priority. An item can be duplicated (Duplicate in its context menu, or ⇧⌘D): the copy has the
same title, notes, priority, estimate, due date, tags and repeat, in the same project, planned for no
day, and a project's copy holds copies of its tasks. Delete Permanently… (context menu, after a confirmation) removes an item,
and what it holds, completed ones too, for good, where dropping only gives it up.
A project's due date ranks the tasks in it, and its estimate is its own, else the sum of its open tasks'.

Calendar (⇧⌘C) lists the days as rows, from two months back to a year ahead,
Sundays tinted, with a mark on a day that has tasks planned for it and another
on a day that has tasks due on it. Click a day to list its tasks in the next
column, and a task to open its card. A plus button at the end of its tasks adds one planned for it; the rest of planning stays in Today.

Review is the other face of Today: the Plan / Review toggle at the top of Today flips between planning a day and looking back on it (⇧⌘N, Plan → Show Day Review). It closes the loop on a day: the tasks planned for it that were done
and the ones not, the minutes each took typed by hand against its estimate,
unplanned minutes, and a one-line note that marks the day reviewed. Each task
not done gets a decision with the same chords as Today (tomorrow, another day,
back to the list, delegate, someday, drop). What a task was estimated and what
it took is shown on the review and on the cards, and never applied to the
estimate.

Reviews (the glasses icon) is the weekly project review. Projects are due for
review once a week by default; the view lists those whose review is due, the
longest overdue first. Pick one to see its card and its tasks, which you can
edit and add to in place, then Mark Reviewed (⇧⌘R) to move to the next. A
project can be reviewed more or less often (or never) from its context menu or
here, and Settings → Global sets the default for all of them. Its card shows the
next review day and how often, and you can move the day on the card, to stagger
projects made together. A project that
is no longer wanted can be dropped (Drop Project: it and its open tasks leave
the lists and the review; the Completed Tasks dropdown lists them, and Reopen brings them back).

Settings has five families, Global, Contexts (a list of contexts, with overrides
for the one picked; Edit Context… in the context switcher opens it on the context
shown), Tips, Calendar (Import Calendar…, how far ahead an import reaches and the subscribed calendars) and This Mac: Global sets the numbers every context falls back to
(default estimate for an unestimated task, the priority and estimate a new
project starts with, the day start and when the day changes), how often projects are reviewed and a default context;
Contexts picks the accent colour for the context picked only. Both pick the accent colour
(Global for all contexts, Contexts for one). Tips turns the header tip on and off and edits the list. This Mac chooses
where the tasks live (see below).

The build is ad-hoc signed: the first launch of a copied app needs
right-click → Open.

## Where the tasks live, and sync between Macs

The first time you start the app, a window asks where to keep the tasks:

- **Dropbox**, the default: a folder the Dropbox desktop app syncs
  (`~/Dropbox/backups/Luthor`; type another folder if yours is elsewhere).
  The folders are created if they are not there. Use it on every Mac and all
  of them show the same tasks.
- **Home Folder**: `~/.luthor/events.jsonl`, on this Mac only.

Change the choice later in Settings → This Mac. Moving to Dropbox copies the
tasks of the Home Folder in the first time, so none are lost; moving back
copies nothing, and the Home Folder keeps the tasks it had.
Luthor warns when the Dropbox folder is not inside a folder Dropbox syncs, and
when it is moved or deleted while the app runs.

How the sync works: Luthor has no sync code of its own. Each Mac appends only
to its own file in the folder, `events-<device>.jsonl`, so two Macs never
write the same file and Dropbox never makes a conflict copy. Every Mac reads
all the files, merges the events and replays them in one order, so all Macs
end with the same state. The app picks up what Dropbox delivers within a
second or two. Wait for Dropbox to finish syncing before you quit a Mac, or
the other Mac sees your latest changes only when that Mac next syncs; nothing
is lost either way.

A Mac's file never grows without end: once it reaches 1 MiB, the next change
seals it as a numbered segment, `events-<device>+000001.jsonl`, and goes on in a
fresh `events-<device>.jsonl`. A sealed segment is never written again, so
Dropbox sends it once. Nothing to do or to look at: the Macs read the segments
along with the rest.

To start fast, each Mac also keeps a private copy of the state it worked out,
`~/.luthor/state-snapshot.json`, on that Mac only. The next start goes on from it
and reads just what was written since. It is a cache: Luthor ignores it when it
is damaged or out of date, and you can delete it.

A Mac is named in the folder after its host name and a random ID the app
makes on first start and keeps on that Mac, e.g. `events-MacBook-3f9a2c1b.jsonl`,
so two Macs with the same host name still write different files. The name is
kept from then on, so a changed host name does not split this Mac's events
across two files. To name a
Mac yourself instead, `defaults write com.gotofritz.luthor LUTHOR_DEVICE_ID
desk` and restart the app (give each Mac a different name).

**Calendar import.** File → Import Calendar… reads an `.ics` file into the
context you are in and Today shows its events as fixed blocks the day's tasks go
round. Times are moved to this Mac's time zone; repeating events come in once.
An event that belongs to your schedule can be matched to one of your tasks from its right-click menu.
Settings → Calendar also subscribes to a calendar by its secret address (Google, Proton):
a name, the address and the context it feeds, with a Refresh button that imports it again.
The address stays in this Mac's Keychain, never in the log.

**Export and import.** File → Export to Text… / Import from Text… copies your
contexts, tags, tasks and projects to and from a readable YAML file. Importing adds
what you do not have yet, so it can merge a file from another Mac. Files
exported before the rename of views to contexts (2026-12-08) are format 1 and are refused:
change `views:` to `contexts:`, each `view:` to `context:` and `format: 1` to `format: 2`.

**Upgrading across the end of task modes (2026-12-21).** Nothing is rewritten and old logs replay as they were: `TaskModeSet` and
`TaskDeferUntilSet` lines stay in the log and are ignored. One optional step makes the planned day of the tasks already planned show as an
entry: quit Luthor, then run `scripts/migrate-plan-entries.sh --device <this Mac's ID> <log folder or events.jsonl>` (the ID is the part of
`events-<ID>.jsonl` that is this Mac's own file; `--check` lists what it would do and changes nothing). It only appends, backs each log file up to
`*.pre-plan-entries` first and writes nothing when run again. Delete the script once every Mac has run it.

**Upgrading across the rename of views to contexts (2026-12-08).** The event log
format changed, so the log needs migrating once. Quit Luthor on every Mac, run
`scripts/migrate-view-to-context.sh <log folder>` for the log folder (the Dropbox
folder, or `~/.luthor` for the Home Folder), which rewrites each `events*.jsonl` and keeps the
old file next to it as `*.pre-context`, then start the new build.
`scripts/migrate-view-to-context.sh --check <folder>` says whether anything is left to migrate.
Older builds cannot read a migrated log. Backups made before (in `backups/`) are
in the old format. Delete the script once every Mac has run it.

**Keeping the log small.** The log keeps every change, so it only grows.
Settings → This Mac → Compact Log… backs up the log files and a YAML copy in a
`backups` folder, then rebuilds the log with one short run of events for each
task and project (time logged and reviewed days are dropped). With Dropbox it
first asks the other Macs, through small `compaction-…` files in the shared
folder, to stop writing, and waits until each has answered and its last
changes have arrived; Cancel or Compact Anyway are there for a Mac that stays
away. See the guide for details.

**Connected devices.** Settings → This Mac lists the Macs that have a log file in the
shared folder. **Disconnect…** retires one that is no longer used: the log is rebuilt
without waiting for it (a compaction that names it), its tasks stay, its file is set
aside, and a `retired-<device>.json` file tells it, if it ever comes back, that it was
disconnected. It can rejoin, start fresh or leave the shared folder; nothing is deleted.

**Backups, privacy and diagnostics.** The log and everything made from it
(backups, the YAML copy, `compaction-…` files) is readable by you only. Luthor
backs up the log by itself once a day while you use it, in
`backups/auto-<date>@<mac>` next to the log, keeping the newest 14 of each Mac's,
and keeps the newest five compaction backups. Failures go to
`~/.luthor/diagnostics.log` on this Mac. The Developer menu's **Developer Mode** makes
that log verbose for 24 hours (commands written, reload and compaction steps, never
the text of a task), and **Find Task by ID…** matches an ID in it to a task. See the guide.

Environment variables override the choice, and are for running the app from a
shell or Xcode: `LUTHOR_SYNC_DIR` (a shared folder), `LUTHOR_LOG` (a single
file) and `LUTHOR_DEVICE_ID`. While one of the first two is set, Settings
shows that it decides.

## Install and releases

```bash
make install   # the app into /Applications
```

`APP_INSTALL_DIR` changes where (`make install APP_INSTALL_DIR=~/Applications`).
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

### On another Mac, without compiling

Every release has `Luthor-<version>.zip` attached. Fetch the latest with the GitHub CLI (`brew install gh`, then
`gh auth login` once; the repo is private, so a browser would need a login
too):

```bash
cd "$(mktemp -d)"
gh release download --repo gotofritz/luthor --pattern 'Luthor-*.zip'
unzip -q Luthor-*.zip
rm -rf /Applications/Luthor.app && mv Luthor.app /Applications/
open /Applications/Luthor.app
```

To update, quit the app and run the same commands; your data lives in the
log, not in the app.

The build is ad-hoc signed, not notarised. `gh` does not mark the download
as quarantined, so the app opens normally. If you download the zip in a
browser, or get it over AirDrop, macOS blocks the first launch: right-click
the app → Open, or clear the flag once:

```bash
xattr -dr com.apple.quarantine /Applications/Luthor.app
```

Notarising (an Apple Developer ID, $99 a year) would remove that step; it is
not set up. The app is not sandboxed either: it reads and writes the log in
the folder you choose, and a sandbox would need a permission prompt for it.

Each release carries a `SHA256SUMS` file and a signed build provenance
attestation, which says the zip was built by this repository's release
workflow from a given commit. To verify a download:

```bash
cd "$(mktemp -d)"
gh release download --repo gotofritz/luthor --pattern 'Luthor-*.zip' --pattern SHA256SUMS
shasum -a 256 -c SHA256SUMS
gh attestation verify Luthor-*.zip --repo gotofritz/luthor
```

## Development

Needs Xcode (for `make app`). Once per checkout:

```bash
make tools   # download the pinned SwiftLint into .tools/; make lint and make check-ci need it
make hooks   # run format, lint and commit-message checks on every commit
npm install -g @fission-ai/openspec@2.4.1   # the specs in openspec/ are read with it (the version CI pins)
```

Then:

```bash
make help       # list every make target with a line on what it does (plain `make` does the same)
make check-ci   # lint, build, tests with a 90% coverage gate, and the Mac app: exactly what CI runs on the Mac
make pins       # check the build is pinned: Actions by commit SHA, container digest, SwiftLint checksum, Xcode, Dependabot
make specs      # check every scenario in openspec/specs has a test that names it, and every such name is a scenario
make test-linux # build and test the package only, no Xcode: runs on Linux too (CI's fast `linux` job)
make bench      # launch and action timings on synthetic 1, 3 and 5 year logs; prints BENCH lines
```

Agent sessions and other machines without Xcode use `make test-linux` for quick
feedback; the Mac job stays the full check.

What the app does and must keep doing is written down as [OpenSpec](https://github.com/Fission-AI/OpenSpec) specs in
`openspec/specs/`, one folder for each area (`repeating-tasks`, `event-log`, …). A test covers a scenario of a spec
with the `.scenario("<area>", "<scenario>")` trait, and `make specs` (part of `make lint`) fails when a scenario has
no test, so specs and tests cannot drift apart. A change to behaviour starts as a change in `openspec/changes/`.

## Repository settings

GitHub settings for this repo live in Terraform, in `infra/`:

- squash merge only, with the PR title as the commit title; auto-merge allowed
- head branches deleted after merge; PRs behind `main` offer "Update branch"
- secret scanning and push protection on
- a ruleset on `main`: changes go through a PR, no force pushes or
  deletion, and the `make check-ci` and `Conventional Commit title` checks
  must pass on a branch that is up to date with `main`

Rulesets on a private repo need GitHub Pro (or a paid plan); on GitHub Free
the apply fails for the ruleset.

### Setup

1. Install Terraform from HashiCorp's tap (Homebrew core no longer ships
   it): `brew install hashicorp/tap/terraform`.
2. Create a [fine-grained personal access
   token](https://github.com/settings/personal-access-tokens/new) for the
   `luthor` repo only (Repository access: Only select repositories). Under
   repository permissions, add **Administration** and switch its access
   from the default Read-only to **Read and write**, then export it:

   ```bash
   export GITHUB_TOKEN=github_pat_...
   ```

3. Initialise, then import the settings that already exist, so Terraform
   manages them instead of trying to create them:

   ```bash
   cd infra
   terraform init
   terraform import github_repository.luthor luthor
   # only if a ruleset already exists; its ID is in the ruleset's URL
   terraform import github_repository_ruleset.main luthor:<ruleset-id>
   cd ..
   ```

4. From the project root, run `make infra`. It runs `terraform init`, shows
   the plan and applies it only if you answer `yes`; anything else is a dry
   run.

   Read the plan before applying: it should only change settings, never
   destroy the repository (`prevent_destroy` blocks that anyway).

### State

State is local, in `infra/terraform.tfstate`, and gitignored. It holds no
secrets but is needed to manage the settings later; if it is lost, run the
imports in step 3 again.

### Changes later

Edit the `.tf` files, then `make infra`. A plan
with no edits shows drift, for example a setting changed in the GitHub UI.

Apply the ruleset only once both checks have run on a PR to `main`, or PRs
wait for checks that never report.
