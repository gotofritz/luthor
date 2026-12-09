# Event reference

What each event in the log means: its fields, which are optional, what replay does with it, and when replay
ignores it. The log's files and line format are in [`log-format.md`](log-format.md); the exact field names are
frozen in `Tests/LuthorStoreTests/Fixtures/frozen-event-fields.txt`, and one example line for every type is in
`golden-log.jsonl`.

**This reference is incomplete.** Only the events listed below are written up so far. Filling in the rest is
tracked in a GitHub issue. Until then the doc comment on each event struct in `Sources/LuthorDomain` is the
source. **Keep this page current:** a change that adds an event type, or adds or changes a field of one, updates
its entry here in the same PR (see `AGENTS.md`).

Every line also carries `id`, `device`, `lamport` and optionally `at` (see `log-format.md`); the tables below
list only what is under `data`. Replay never fails on an event it sets aside: it counts it by reason
(Settings → This Mac) and moves on.

## Calendar import

An event of a calendar read from an `.ics` file or URL, placed on the user's days. It is identified by the
source calendar, its `UID` and, for one occurrence of a repeating event, its `RECURRENCE-ID`: writing the same
identity again changes the event.

### `CalendarEventImported`

Adds an imported event, or replaces the one with the same `calendarID` + `uid` + `occurrence`.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | the source calendar, as the user's setup named it |
| `uid` | string | the event's `UID` in the source |
| `occurrence` | string, optional | the `RECURRENCE-ID` as written, for one occurrence of a repeating event; left out otherwise |
| `contextID` | string | the context whose days show the event |
| `title` | string | the event's summary |
| `start` | date `YYYY-MM-DD` | the first day, in the user's time zone |
| `startMinute` | int, optional | minutes after midnight, 0 to 1439 |
| `end` | date `YYYY-MM-DD` | the last day (for a whole-day event, the last day it covers, not the exclusive `DTEND` of the source) |
| `endMinute` | int, optional | minutes after midnight, 1 to 1440 |

`startMinute` and `endMinute` are both present (a timed event) or both absent (a whole-day event).

Replay ignores the event when the context does not exist (`contextMissing`), or when the times make no stretch
(`invalidPlacement`): `end` before `start`, one minute without the other, a minute outside the day, or on one
day an end that is not after the start. Deleting the context takes its imported events with it. Compact Log
carries these events over, since an export cannot hold them.

### `CalendarEventRemoved`

Takes an imported event off the days, written for each event the user confirmed the source no longer has.

| Field | Type | Meaning |
|-------|------|---------|
| `calendarID` | string | as in `CalendarEventImported` |
| `uid` | string | as in `CalendarEventImported` |
| `occurrence` | string, optional | as in `CalendarEventImported` |

Ignored (`itemMissing`) when no event has that identity.
