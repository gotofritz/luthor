# Product and architecture

Status: merged 2026-12-07 from the initial plan (`20260512_initial_plan.md`)
and the ALPEN product spec (`20261015_alpen.md`). Both are kept as they were
in `docs/archive/`, with the build-order roadmap (`20261016_incremental_roadmap.md`,
all its design decisions) and the audits (`01-issues.md`). Do not load the
archive unless a decision here needs its history.

Where this file and `docs/guide.md` differ, the guide is right: it describes
what ships. What is still to do lives in GitHub issues, and iOS in
`20261018_ios_app.md`.

## What Luthor is

A personal task system (OmniFocus as a reference) built around the ALPEN
daily-planning method, for one user and built to last. Fast capture and
interaction come first. Work and private tasks are kept apart by contexts.
Strictly task execution: notes live in Joplin.

## Architecture in short

The rules, layers and boundaries are in `AGENTS.md`. The choices behind them:

- **Local-first, event-sourced.** An append-only log is the truth; reducers
  are pure; replay in any order gives the same state
- **No Apple Developer dependency for now.** A Mac reads a Dropbox folder
  directly (one `events-<device>.jsonl` per device, merged on read). The
  Dropbox API behind a `Transport` protocol is needed only for iOS; CloudKit
  would need the paid Developer Program and is parked
- **Log in segments.** A device's file is sealed into numbered, immutable segments at 1 MiB
  (`docs/log-format.md`), so a sync sends each once. A saved
  copy of the replayed state (`~/.luthor/state-snapshot.json`, this Mac only, disposable like SQLite) lets
  a start read only what came after it; an event that sorts before it, written by a Mac that was offline,
  sends the reader back to the whole log. Compact Log stays the way to make the log smaller
- **Devices are files.** There is no device registry: the Macs that use a folder are the ones with a log file in it. Disconnecting
  one is a compaction that names it, and a `retired-<device>.json` record keeps it out of the log until it rejoins
  (`docs/plans/20261211_connected_devices.md`)
- **SQLite (GRDB) only if replay gets measurably slow.** The in-memory reducer
  state is the read model today
- **Thin SwiftUI views** over tested view models; Mac first, iOS later

## The ALPEN method

- **A, Aufgaben notieren:** capture tasks fast in the Inbox
- **L, Länge schätzen:** estimate each task's duration before planning it
- **P, Pufferzeiten einplanen:** leave room for interruptions. The original
  spec had a protected buffer and a capacity meter; both were removed in #173
  (one global day start remains) and can return if missed
- **E, Entscheidungen treffen:** prioritise, schedule, defer, delegate or drop
- **N, Nachkontrolle:** review the day, compare estimate with time spent,
  carry the rest forward

The aim is a realistic plan for the day, not a longer list.

## Rules that must hold

- **Priority, due date, scheduled day, order and estimate are separate
  things.** Priority (A critical, B important, C optional, someday not
  committed) is importance, never order or deadline
- A due date is never an automatic scheduled day; work is never scheduled
  before it is available; hard deadlines differ from target dates
- Suggested order is deterministic and explained: priority first, then
  deadline, project order and capture order. The user's manual order wins
- Nothing is discarded automatically. Rescheduling and carry-over keep the
  task's identity, never a duplicate
- Someday tasks stay unscheduled until promoted
- Estimates are the user's: history informs them, never rewrites them
- Overload is shown, informatively and never punitively

## Interface principles

Fast capture, low-friction planning, advanced fields out of the way until
needed, keyboard-first where practical, duration visible while planning.

## Not in scope

Calendar integration beyond what is in issues, AI estimates, dependency
graphs, automatic optimisation, and note-taking.
