# Connected devices

Status: built for #272, except the `docs/ui-reference.md` figure (needs a screenshot) and a check on two real Macs. Archive this plan once both are done.

A Mac that stops using Luthor leaves its log in the shared Dropbox folder for
good: `events-<device>.jsonl` and its segments stay, every other Mac keeps
reading them, and nothing in the app shows they are there. This plan adds a
**Connected Devices** panel to Settings → This Mac that lists them and lets you
disconnect one safely, and says what a Mac does when it finds it was
disconnected.

## What exists today

- Each device appends only to its own files; reading merges them all. A file is
  never edited by another device (`docs/log-format.md`).
- A device's name is the host name plus the start of a machine ID kept on that
  Mac (`LuthorConfiguration`). Nothing else says who a device is or when it was
  last used.
- **Compact Log** already removes other devices' files: it folds the whole
  library into this Mac's file and sets the others aside as
  `events-<mac>.jsonl.compacted-<stamp>`, after a backup in
  `backups/compact-<stamp>`. Its handshake (`CompactionHandshake`) asks every
  Mac to stop writing, waits for each to answer, and one open request at a time
  is allowed. **Compact Anyway** skips the waiting.
- So an obsolete device can be removed today, but you cannot see which devices
  there are, you cannot say "this one only", and a Mac that was left out finds
  out nothing: it just starts writing a fresh file, or Dropbox puts its old
  file back, and its old history is replayed on top of the compacted log.

The key fact: **deleting a device's file loses the events in it** unless the
library state they made has been folded into another file first. Compaction is
exactly that fold. Disconnecting is therefore compaction with a named target,
not a separate delete.

## Decisions on the questions in the ticket

### One Mac wants to stay, another wants to kick it out

Whoever disconnects has the final say, but a device that is alive can say no
first, and nothing is deleted either way.

- The disconnect is a compaction request that names the devices to retire
  (`retiring`, a new optional field of the request file). Retired devices are
  not waited for. Every other device answers as it does today: it stops writing.
- A device named in a request shows "Mac A is disconnecting this Mac" with
  **Stay Connected**, which cancels the request (the existing cancel file). The
  asker sees "declined by <device>". Answering at all means someone is at that
  Mac, so a surprise should stop and ask.
- The asker may then press **Disconnect Anyway** (today's Compact Anyway). That
  is the kicker taking precedence. A Mac that does not answer within the
  request's ten minutes cannot veto at all, which is the obsolete-device case.
- No canonical device. There is one user, and the first Mac is the likeliest to
  be the dead one, so a Mac that cannot be removed would be the wrong rule.
  Intent is the person's latest click.
- A Mac cannot disconnect itself in this panel (its own row has no button).

### A kicks B while B kicks A

The handshake already allows one open request, the lowest ID wins and every
Mac agrees which that is (`openRequest()`). The other request is shadowed, and
its writer cancels it when it sees that. The winner proceeds; the loser is
retired, or declines. After the compaction the loser is retired and may not
start a compaction (see below), so its shadowed request can never run. Exactly
one Mac is disconnected, deterministically, and nothing needs a new rule. This
needs an acceptance test with two simulated devices writing requests together.

### Safety delay and "cease activity" events

No new events and no timer.

- "Cease all activity" is the acknowledgement that exists: a Mac that has
  answered refuses appends (`PausableEventLog`). Reuse it.
- The delay is the request's ten minutes, plus a check before it starts: the
  panel shows each device's last activity and event count, and a device active
  in the last 30 days needs a typed confirmation (its name), as a likely
  mistake. The 30 days is a first guess, to be tuned in use.
- Events stay out of it on purpose. The log is frozen, a "device left" fact is
  not a library fact, and events get folded away by Compact Log, so the
  record of a disconnection must outlive compaction. Small files in the shared
  folder do, as the handshake's do.

### A Mac that finds it was disconnected

The disconnecting Mac writes `retired-<device>.json` (who, when, which
compaction) into the shared folder; the retired Mac never writes it. It is the
only record, and it makes the rest simple:

- **Readers ignore a retired device's log files.** If the retired Mac changed
  its file offline while another Mac renamed it, Dropbox makes a conflict and
  keeps two versions: the file comes back, and a copy such as
  `events-<device> (conflicted copy).jsonl` may appear. Neither re-enters the
  state. Matching must be by the device's stem, as `DeviceFilesEventLog.file`
  already does for conflict copies, not by the exact file name (the token read
  from a conflict copy's name is not the device's).
- **A retired Mac does not write, and does not start a compaction.** At start
  (and when the file appears while the app is open) it shows "This Mac was
  disconnected by <device> on <day>" and offers:
  - **Rejoin**: delete the retired file. Its log files count again. This is
    safe because replay is idempotent by event ID and ordered by Lamport
    counter, and the compacted events have later counters: its offline changes
    merge, its old history is overridden by the folded state. Default, because
    a mistaken disconnect costs nothing.
  - **Start Fresh**: set the Mac's own files aside (`.retired-<stamp>`, not
    deleted) and make a new machine ID, so it is a new device that reads
    everything and has no history of its own. Its unsynced changes are not in
    the library; they stay in the set-aside file.
  - **Use Home Folder** (existing storage choice) to leave the shared folder.
- It never resets to a blank state by itself and never deletes anything. Data
  that matters is always in the set-aside files and in `backups/compact-<stamp>`
  (kept: newest five), so "undo" is the backup that exists today.
- Tombstones stay until you press **Forget** on a disconnected device in the
  panel; they are tiny.
- Not covered here: someone deleting the whole log folder by hand. The
  existing "folder is missing" warning stays as it is; Dropbox's own version
  history is the way back.

## What is built

1. **Device directory** (`LuthorStore`): scan the shared folder and give each
   device its name, file and segment count, bytes, event count, last activity
   (the latest `at`, else the file's date) and whether it is this Mac or
   retired. Pure functions over a folder; tests on a temporary directory.
2. **Retirement files**: `retired-<device>.json` read and written like the
   handshake files (private, one writer); readers skip a retired device's
   files in `DeviceFilesEventLog`. Tests: skipped on read, replay equals the
   state without it, a restored file and a conflicted copy stay out.
3. **Handshake with a target**: the request carries `retiring`; `waitingFor`
   leaves them out; `LogCompactor` writes the tombstones in the same swap, and
   refuses to retire this Mac. Tests: only the named devices are retired, the
   others' files stay, the backup holds every file, two requests at once give
   one winner.
4. **Retired Mac start-up**: the gate and its three choices in
   `StorageController`. Test: a Mac with a tombstone appends nothing until it
   chooses; Rejoin brings back its offline events.
5. **The panel** (`SettingsColumnsView`): the device list, Disconnect with the
   confirmation, "Waiting for …" and declined states, Stay Connected on the
   target, Forget.
6. **Docs**: `docs/guide.md`, `docs/log-format.md` (the new files),
   `docs/ui-reference.md` and its figure (needs a screenshot from the
   developer), the code map in `AGENTS.md`, and the architecture plan's sync
   line.

Acceptance tests, named from the flows: *an unused Mac is disconnected and its
tasks are still there*, *two Macs disconnect each other and one stays*, *a
disconnected Mac comes back and rejoins without losing its offline changes*, *a
Mac that is alive says no*.

No event type is added, so the golden log and the frozen lists do not change.
Following the repository rule, no build is kept compatible with an older one's
request files.

## Open questions

- A Mac leaving the shared folder on purpose from its own row is left out.

Settled: disconnecting always compacts (confirmed). The panel says so before
it starts, since it rewrites the whole log.

Built differently from the sketch: Start Fresh sets the files aside and quits
the app, which makes the new machine ID at the next start, since the device
name is fixed for a running app. A Mac being disconnected stops writing at
once (it answers the request) and can still say no.
