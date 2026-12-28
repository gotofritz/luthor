# Design

The reasons behind Luthor, and the decisions to keep. The rules, layers and boundaries are in
`AGENTS.md`, what the app does is in `openspec/specs/`, and what is still to do is in GitHub
issues. Where this file and `docs/guide.md` differ, the guide is right: it describes what ships.

## What Luthor is

A personal task system (OmniFocus as a reference) built around the ALPEN daily-planning method,
for one user and built to last. Fast capture and interaction come first. Work and private tasks
are kept apart by contexts. Strictly task execution: notes live in Joplin.

## The ALPEN method

- **A, Aufgaben notieren:** capture tasks fast in the Inbox
- **L, Länge schätzen:** estimate each task's duration before planning it
- **P, Pufferzeiten einplanen:** leave room for interruptions. There was once a protected buffer
  and a capacity meter; both were removed in #173 (one global day start remains) and can return
  if missed
- **E, Entscheidungen treffen:** prioritise, schedule, defer, delegate or drop
- **N, Nachkontrolle:** review the day, compare estimate with time spent, carry the rest forward

The aim is a realistic plan for the day, not a longer list.

## Rules that must hold

- **Priority, due date, scheduled day, order and estimate are separate things.** Priority
  (A critical, B important, C optional, someday not committed) is importance, never order or
  deadline
- A due date is never an automatic scheduled day; work is never scheduled before it is available;
  hard deadlines differ from target dates
- Suggested order is deterministic and explained: priority first, then deadline, project order and
  capture order. The user's manual order wins
- Nothing is discarded automatically. Rescheduling and carry-over keep the task's identity, never
  a duplicate
- Someday tasks stay unscheduled until promoted
- Estimates are the user's: history informs them, never rewrites them
- Overload is shown, informatively and never punitively

## Interface principles

Fast capture, low-friction planning, advanced fields out of the way until needed, keyboard-first
where practical, duration visible while planning.

## Architecture

- **Local-first, event-sourced.** An append-only log is the truth; reducers are pure; replay in
  any order gives the same state. Events are ordered by Lamport counter, then device, then event
  ID, because the clocks of two Macs do not agree
- **State is derived, not stored.** Status, minutes and the like are computed by the reducer. Only
  decisions are events
- **Contexts share one log.** Work and private sync together, and the domain keeps them apart:
  every query names a context. Separate logs stay possible if a work machine must not hold private
  data
- **No Apple Developer dependency for now.** A Mac reads a Dropbox folder directly (one
  `events-<device>.jsonl` per device, merged on read). The Dropbox API behind a `Transport`
  protocol is needed only for iOS; CloudKit would need the paid Developer Program and is parked
- **Log in segments.** A device's file is sealed into numbered, immutable segments at 1 MiB
  (`docs/log-format.md`), so a sync sends each once. A saved copy of the replayed state
  (`~/.luthor/state-snapshot.json`, this Mac only, disposable) lets a start read only what came
  after it; an event that sorts before it, written by a Mac that was offline, sends the reader back
  to the whole log. Compact Log stays the way to make the log smaller
- **SQLite (GRDB) only if replay gets measurably slow.** The in-memory reducer state is the read
  model today
- **Thin SwiftUI views** over tested view models; Mac first, iOS later

## Series, steps and blocks

A repeated task, and a task split in parts, were once **copies** of a task (#275). Finished copies
piled up in every view, and the time spent on one job could not be added up. So:

- **The work keeps one identity.** A series is one standing task, done many times. Steps are one
  job in several parts. Neither makes a copy
- **A block is not a task.** It is a stretch of the calendar that points at one, or at none for
  untracked time such as lunch. A task can have several blocks, so splitting needs no copy
- **Entries are events with their own IDs**, not lines parsed out of the notes: two Macs that add
  one at once must both keep theirs, and the reviews add up minutes without parsing
- **A ticked entry's times are a snapshot**, not a link to its block
- **Nothing is completed silently.** The review suggests that blocks that have ended were done, and
  the user confirms: the log never says something was done that the user did not
- **A steps task's estimate is its own**, the budget for the whole job, and never the sum of its
  steps

## Connected devices

- **Devices are files.** There is no device registry: the Macs that use a folder are the ones with
  a log file in it
- **Disconnecting is a compaction that names a device.** Deleting a device's file would lose its
  events, unless the state they made is first folded into another file, and compaction is that fold
- **The record of a disconnection is a file, not an event** (`retired-<device>.json`). Compact Log
  folds events away, and the record must outlive it. It also keeps the device's old files out if
  Dropbox puts them back or makes a conflicted copy
- **Whoever disconnects has the final say, but a Mac that is alive can say no first.** No Mac is
  the main one: the first is the likeliest to be the dead one
- **Two Macs that disconnect each other** need no rule of their own: only one request can be open,
  and every Mac agrees that the lowest ID wins
- **Rejoining is the default** for a disconnected Mac, since a mistake then costs nothing: replay
  is idempotent, and the folded state has later counters than the Mac's old history. A Mac never
  resets itself, and nothing is deleted, only set aside
- **Thirty days** without activity before a Mac can be disconnected without typing its name is a
  first guess, to tune in use

## iOS, later

Not before the Mac app has had real daily use, and the user decides to go. iOS is a second client
of the same log. The issues, in order: #190 (Dropbox API sync), #108 (shared SwiftUI views), #191
(the app) and #192 (CI and distribution). #47 (CloudKit) is only for if the Dropbox API proves
wrong.

The paid Apple Developer Program (about $99 a year) is needed for TestFlight and CloudKit. Without
it a free provisioning profile expires every 7 days. That is decided with #191; #190 and #108 do
not need it.

## Not in scope

Calendar integration beyond what is in issues, AI estimates, dependency graphs, automatic
optimisation, and note-taking.
