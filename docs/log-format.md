# The event log format

The log is the source of truth, so its format is a public, persisted format on
every device. This page says what it is and how it may change. The rules that
guard it are in `AGENTS.md` (Event-sourcing rules); the code is
`Sources/LuthorStore/JSONLinesEventLog.swift` (the line codec) and `EventTypeRegistry.swift` (the types).

## Files

- Home Folder: one file, `~/.luthor/events.jsonl` (or `LUTHOR_LOG`).
- Shared folder (Dropbox): for each device, an open file `events-<device>.jsonl` and
  its sealed segments `events-<device>+000001.jsonl`, `…+000002.jsonl` and so on.
  A device appends only to its own open file; reading merges every file of every device.

Files are append-only text, one JSON object for each line, ending in a newline.

### Segments

When the open file has reached 1 MiB (`DeviceFilesEventLog.defaultSegmentBytes`), the next
append renames it to the next segment number (a rename, so nothing is copied or cut) and
writes to a fresh open file. A sealed segment is never written again: its bytes are the
same for ever, so a sync service sends it once. (A reader that was following the open file
reads the whole log again after a rotation, once a megabyte.) The `+` that marks a segment cannot occur in a device's file name (a name is
made of letters, digits, `.`, `_` and `-`), so no device can be mistaken for the segment of
another. A segment may hold only its own device's events, as the open file may. The Home
Folder log (`~/.luthor/events.jsonl`) is a single file and is not sealed.

Compact Log folds all of a device's files into one open file; the segments and the other
devices' files are set aside as `<name>.compacted-<stamp>`, which no reader takes for a log.
The compaction handshake counts a device once, however many segments it has, and waits until
all of its events (open file and segments) have arrived.

### Disconnected devices

Disconnecting a device (Settings → This Mac → Connected devices) is a compaction whose
request (`compaction-<id>-request.json`) carries `"retiring": ["<device>", …]`, the tokens of the devices
to disconnect; they are not waited for. When it is done the Mac that compacted writes
`retired-<device>.json` (`device`, `retiredBy`, `at`, `compaction`) for each, and nothing
else writes it. While that file exists, every reader leaves out the device's open file, its
segments and its conflicted copies, and the device does not append. Deleting the file
(Rejoin, or Forget) reads them again; replay is by event ID and Lamport counter, so what
the device wrote meanwhile merges with the rebuilt log. A device that starts fresh sets its
files aside as `<name>.retired-<stamp>`, which no reader takes for a log. These are
files of the shared folder, not events: the event format does not change.

## A line

```json
{"at":"2026-12-09T11:37:01Z","data":{…},"device":"mac","id":"…","lamport":7,"type":"TaskCaptured"}
```

| Field | Meaning |
|-------|---------|
| `type` | the event type, such as `TaskCaptured`; never renamed |
| `data` | the payload of that type |
| `id` | unique event ID |
| `device` | the device that wrote it |
| `lamport` | the ordering counter (at most 2^53) |
| `at` | optional: when the event was written, by the clock of the device that wrote it, as UTC to the second (`2026-12-09T11:37:01Z`, years 0001 to 9999) |

Replay orders by `lamport`, then device, then ID, and applies each ID once, so
the same events in any arrival order give the same library. `at` is for people
and tools reading the log: replay never looks at it, and a device's clock may be
wrong. A line without it (every line written before it existed) is as valid as one
with it; a line whose `at` is not in the form above is damaged, like any bad field.
Events written by Compact Log's rebuild carry the time of the compaction; the plan
and review events it carries over keep the `at` they had.

## The saved state

A Mac keeps a cache next to nothing it shares: `~/.luthor/state-snapshot.json`, the state a replay made, the
point in each log file it was read to, and the last event in replay order. It is private (`0600`), never
synced, and never the truth: delete it and the next start replays the log. The app writes it after reading
the log once 1000 events have been held since the last one, and the next start goes on from it, reading only
what was appended after (across a file sealed into a segment too).

It is not trusted, and the log is read whole, when: the file is damaged; its `revision`
(`StateSnapshotFile.revision`) is not this build's; it was made for another log or device; a file it read has
shrunk, gone or been replaced (Compact Log, Repair Log, a restored backup); or an event of another Mac sorts
before the last one it holds, as one written while that Mac was offline can (a replay puts it in its place).

`revision` must be raised whenever what a replay makes of the same events changes, or the state gains or
loses a field. `StateSnapshotTests` fails then, by replaying the golden log and comparing it with
`Fixtures/golden-snapshot.json`; regenerate that file by running the test with `LUTHOR_WRITE_GOLDEN_SNAPSHOT=1`.
This is not a version marker for the log: nothing of the saved state is ever written to it.

## What may change, and what may not

The format is frozen. A change must be additive:

- A new event type: older builds skip the line and leave it in the log.
- A new optional field in a payload: older builds ignore it.
- A new value in a closed enum: older builds skip the whole event (as for an
  unknown type) and leave it in the log.

Never rename a field, change what one means, or remove a type. Tests guard this:
`Fixtures/frozen-event-types.txt` lists every type name and `Fixtures/frozen-event-fields.txt` the
payload fields of each, as written in the log. A test fails if a type or a field is renamed or
removed, or if a new one is not added to its list on purpose. The golden log
(`Tests/LuthorStoreTests/Fixtures/golden-log.jsonl`) has a line for every type, with every optional
field present on some line, and must always replay to `golden-state.yaml`; a pull request that
adds a type or a field adds lines to it.

A due date can carry a time of day: `TaskDueSet` has an optional `minute` (minutes after midnight, 0 to 1439),
left out for a due date with no time, which is read as due at 09:00. A `TaskDueSet` that sets a new date without a `minute` clears the time.

A breaking change needs a one-off migration script that rewrites the log, a tested backup of the log
before it runs, and a breaking (`!`) Conventional Commit, so that the release says the log needs migrating.
Luthor has one user, so an old build is not kept working beside a new log.

There has been one, on 2026-12-08, when what the app called a view became a context: `viewID` is now
`contextID`, and `ViewCreated`, `ViewRenamed` and `TaskMovedToView` are `ContextCreated`, `ContextRenamed` and
`TaskMovedToContext`. The YAML export went to format 2 with it. `scripts/migrate-view-to-context.sh` rewrites a
log, and goes once every Mac has run it.

## Adding an event type

One row in `EventTypeRegistry` (`Sources/LuthorStore/EventTypeRegistry.swift`) names the type and
its payload struct; the line codec reads and writes through that table and nowhere else. Besides
the row, the type needs its case in `EventPayload`, in `EventPayload.data` and in
`isBeyondExport` (switches with no default, so the build fails until each is done), its entry in
the two frozen lists, and a golden log line.
Its entry in [`event-reference.md`](event-reference.md) is written in the same PR, and updated whenever a field
of an existing type is added or changes.
