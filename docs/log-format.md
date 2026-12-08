# The event log format

The log is the source of truth, so its format is a public, persisted format on
every device. This page says what it is and how it may change. The rules that
guard it are in `AGENTS.md` (Event-sourcing rules); the code is
`Sources/LuthorStore/JSONLinesEventLog.swift` (the line codec) and
`Sources/LuthorStore/LogFormat.swift` (the version marker).

## Files

- Home Folder: one file, `~/.luthor/events.jsonl` (or `LUTHOR_LOG`).
- Shared folder (Dropbox): one file for each device, `events-<device>.jsonl`.
  A device appends only to its own file; reading merges them all.
- `format-version`, in the same folder as the log files: the log format
  version, as a number on one line (`1`).

Files are append-only text, one JSON object for each line, ending in a newline.

## A line

```json
{"data":{…},"device":"mac","id":"…","lamport":7,"type":"TaskCaptured"}
```

| Field | Meaning |
|-------|---------|
| `type` | the event type, such as `TaskCaptured`; never renamed |
| `data` | the payload of that type |
| `id` | unique event ID |
| `device` | the device that wrote it |
| `lamport` | the ordering counter (at most 2^53) |

Replay orders by `lamport`, then device, then ID, and applies each ID once, so
the same events in any arrival order give the same library.

## What may change, and what may not

The format is frozen. A change must be additive:

- A new event type: older builds skip the line and leave it in the log.
- A new optional field in a payload: older builds ignore it.
- A new value in a closed enum: older builds skip the whole event (as for an
  unknown type) and leave it in the log.

Never rename a field, change what one means, or remove a type. The golden log
(`Tests/LuthorStoreTests/Fixtures/golden-log.jsonl`) has a line for every type
and must always replay to `golden-state.yaml`; a pull request that adds a type
adds lines to both.

## The version marker

`LogFormat.current` is the version a build reads and writes. It is **1** and
stays there for as long as changes are additive.

- A build that writes finds the marker first. If it holds a number above the
  build's own, the build refuses the write (`newerFormat`) and the app says the
  log is from a newer version and asks for an update. Nothing is written.
- A build still reads such a log: the marker only stops writing.
- A missing marker, or a lower one, is raised to the build's own version after
  the build's first write. A marker is never lowered.
- A marker that does not hold a number also refuses the write; delete the file
  once the cause is clear and the next write makes a new one.

Raising `current` is the one way to make a change that cannot be additive. It
needs the one-off migration script, a tested backup of the log before it runs
and a breaking (`!`) Conventional Commit, as `AGENTS.md` says. Builds from
before the marker existed do not look for it, so it protects against writes by
builds that have it.
