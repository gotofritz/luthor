# Luthor UI reference

A shared vocabulary for the parts of the window, so a bug report, an issue or a
prompt can say "3.5.4" or "the Priority buttons of the Card" and mean one thing.
Each label has a number (as on the figures) and a name (as in the text). Use
either; the name is easier to read, the number cannot be mistaken.

The figures use made-up tasks and projects. For what each part *does*, see the
[user guide](user-guide.md); this page only names things.

**Keep this page current.** A change to the UI that adds, removes, renames or
moves a part named here updates this page and its figure in the same PR (see
AGENTS.md).

## Numbering

- **No prefix**: a part shared by several views (`1`, `2`, `3.x`, `4`, `5`)
- **Prefix**: a part of one view: `IN` Inbox, `PR` Prios, `TD` Today, `CA`
  Calendar, `RV` Reviews, `TG` Tags, `ST` Settings
- A dot goes one level in: `3.5.4` is a part of `3.5`

## The window

![The Projects view with every part numbered](images/ui/projects.png)

| Label | Name | What it is |
|-------|------|------------|
| 1 | **Header** | The blue band across the top, in the accent colour of the context |
| 1.1 | **View title** | The name of the view ("Projects"), with the name of the context in small capitals above it ("HOME") |
| 1.2 | **Tip** | The line of text on the right of the header, picked once a day from the tips in Settings → Tips (see [Tips](user-guide.md#tips)). Click it to hide it until tomorrow. Empty when tips are off (not in the figure) |
| 2 | **Rail** | The narrow bar on the left: the mountain mark, the views (Inbox, Projects, Prios, Today, Calendar, Reviews, Tags) and Settings pinned to the bottom |
| 3 | **Browser** | The main area under the toolbar: a row of columns, the Miller columns of the view picked |
| 4 | **Column grip** | The small grip at the foot of a column's right edge; drag it to resize the column, double-click to fit it (see [Resizing the columns](user-guide.md#resizing-the-columns)) |
| 5 | **Toolbar** | The bar between the header and the browser |

The toolbar holds, from left to right: **5.1 Search** (a box as wide as the first column, with a cross inside it that clears it, that narrows the list on
screen to the tasks and projects whose title or notes contain the text), **5.4 Tags filter**,
**5.5 Priority filter**, **5.6 Dates filter** and **5.8 Mode filter** (each opens a popover of choices to tick, with the number ticked
in its title), in the Projects view **5.2 Complete Project**, and **5.3 Context switcher** at the far
right (the current context's name with a chevron). While a tag, priority, date or mode is set, **5.7 Filter chips**, a row
under the toolbar, shows each tag, priority, date and mode set (not the search text) with a cross to drop it, and Clear. In the Inbox the **IN1 Capture
field** sits under the toolbar. The figure of the toolbar has not been updated for 5.4 to 5.8 yet.

## Columns, rows and cards

Every view is made of columns: a list, then the list of what you pick in it,
and at the end a card.

| Label | Name | What it is |
|-------|------|------------|
| 3.1 | **Column** | One list in the browser. In Projects the first one is the **Top-level project column** |
| 3.2 | **Column header** | The sticky bar above a list: the sort and filter cells, one over each row cell, and at its right end 3.2.1 |
| 3.2.1 | **Column settings button** | The sliders icon at the right end of a column header; opens 3.2.2 |
| 3.2.2 | **Column settings popover** | Switches for the Done, Duration, Priority and When cells, plus the Completed Tasks and Future Tasks windows |
| 3.3 | **Add button** | The plus at the foot of a column: adds a task or project to it |
| 3.4 | **Edit button** | The pencil on a project's row; swaps the list of its contents for its card, and back |
| 3.5 | **Card** | The column at the end of the row, showing the task or project picked |
| 3.6 | **Row** | One task or project in a list |
| 3.7 | **Results column** | In Projects, while something is searched for or filtered, a column that slides in at the left of the others and lists every matching task and project with the projects it is filed in; picking one opens its path in the columns (not in the figure) |

![The column settings popover](images/ui/column-settings.png)

| Label | Name |
|-------|------|
| 3.2.1 | Column settings button |
| 3.2.2 | Column settings popover |
| 3.2.3 | Completed Tasks window (how far back finished tasks are listed; each view keeps its own, and only the Inbox, Projects, Prios and the weekly review's tasks have it) |
| 3.2.4 | Future Tasks window (how far ahead tasks are listed) |

### Parts of a row (3.6)

From left to right, as a task row shows them (a project row starts with a list
icon and ends with a chevron, and its pencil is 3.4):

| Label | Name |
|-------|------|
| 3.6.1 | **Done circle**: click to complete the task |
| 3.6.2 | **Duration**: the estimate, such as `15m` |
| 3.6.3 | **Priority icon**: thunderstorm (Critical), drizzle (Important), cloud (Optional), moon with stars (One day) |
| 3.6.4 | **When**: the day planned for, else the deadline, in smaller type (shown in Prios, Today and Reviews) |
| 3.6.5 | **Title** |
| 3.6.6 | **Tag chips**: `@name`, after the title |
| 3.6.7 | **Waiting mark**: a purple hourglass before the title of a task that is waiting for someone (every list but Today's; not yet on the figures) |

### Parts of the card (3.5)

The card of an open task (a project's card has the same top, plus its kind and
review fields). Each part is changed by clicking it and kept at once.

| Label | Name |
|-------|------|
| 3.5.1 | **Project picker**: the pulldown at the top, showing where the item is filed |
| 3.5.2 | **Task Done** button (tasks; Done This Time for a task that repeats; Add Tasks is in the task's context menu) / the project card has no such button |
| 3.5.3 | **Tags field**, after the tag icon |
| 3.5.4 | **Priority buttons**: the row of four icons |
| 3.5.5 | **Estimate slider**, with the cross that clears it (projects; a task's is 3.5.9b, under its entries) |
| 3.5.6 | **Deadline row** (checkbox, day, time of day) |
| 3.5.7 | **Follow up row** (checkbox, day) with a "Waiting for Sam" line below it, for a task that is waiting for someone only. There is no Planned for row and no Start row: the day a task is planned for is the date of an entry (3.5.9a) |
| 3.5.8 | **Repeat row** (every n days, weeks, months, years; from the deadline or after it is done). A task that repeats holds its next occurrence as an entry |
| 3.5.9a | **Entries list** (an entry is one line of it: a part of the task, or one time it was done), headed Entries, with a **Log Done** button beside the heading for a task with no repeat, or a **Task finished** button for a task with one (not in the figure): a line for each entry with its tick box and, in front of its text, its day, start time and minutes (`2026-03-22 14:33 30m Talk to lawyer`; an entry with a block always shows its block's, ticked or not, and is highlighted while the pointer is over its block). The date of an entry that is not ticked and has no block is a button that plans the task for that day and puts a block for that entry on it, and a calendar icon beside it (the only thing, for an entry with no date) picks another day and does the same (its popover has Today and Tomorrow buttons above the calendar); the day and times of an entry that has a block are a link that shows that block on the Today grid, from whichever view you are on, with the task selected; a click on the text edits the text only. An "Add an entry" field (not in the figure) adds one |
| 3.5.9b | **Each block slider**: the task's estimate, directly below the entries (or their heading when there are none): the length of each block, with the cross that clears it |
| 3.5.10 | **Additional info**: the notes as a bullet list and its "Add a note" field |

The line under the picker ("Created 2026-12-01") and the **Title field** under
Add Tasks are not numbered; call them the Created line and the Title field.

## Views

### Inbox

![The Inbox](images/ui/inbox.png)

The Inbox is the plain columns (1, 2, 3.1, 3.2, 3.6) with one addition:

| Label | Name |
|-------|------|
| IN1 | **Capture field**: "New task in Inbox", always focused, takes `!a`, `!b`, `!c`, `!someday` and `<n>m` |

The card (3.5) opens at the right of the list when a task is picked.

### Projects

See the first figure. The browser shows one column per level of the project
tree, then the card; clicking the pencil (3.4) puts a project's card in place of
the list of its contents.

### Prios

![Prios](images/ui/prios.png)

| Label | Name |
|-------|------|
| PR1 | **Priority column**: Critical, Important, Optional, One day, No priority. Click one, shift-click a range or ⌘-click to add |
| PR2 | **Task column**: the tasks of the priorities picked, as one list under one header |
| PR3 | **Priority add button**: adds a task with that priority; one for each priority picked |

### Today

![Today](images/ui/today.png)

Today has two big columns, the **Day column** on the left and the **Candidates
column** next to it, then the card (3.5).

| Label | Name |
|-------|------|
| TD1 | **Mode toggle**: Plan / Review; flips the day column to the day looked back on |
| TD2 | **Day header**: ◀ ▶ arrows and "Monday 2026-12-07" in an area of fixed width, so the arrows stay put, and a Today button at the right that is greyed while the day shown is today |
| TD3 | **Day tools**: add a task for the day shown, add a block of untracked time, zoom out, zoom in |
| TD4 | **Hour grid**: the hours of the day, from the day start, scrolled; press and drag on an empty place to draw a new task (a dashed band, red where it would hit something) |
| TD5 | **Block** (not in the figure): a task laid out on the grid, as tall as its estimate, or as tall as its own block when it has one; a multiple task can have several (a standalone task one open block); its tick is a square for a multiple task, ticking the block and its entry like a checkbox, and round for a standalone task, completing it; it is highlighted while the pointer is over its entry; its right-click menu has Edit Times…, Add Another Block (multiple tasks, and a standalone task with no open block), Mark Block Done (Done for Now and Finished for a multiple task), Remove This Block, Back to Candidates, Move Earlier, Move Later and Task Finished (steps and series only) |
| TD6 | **Untracked block** (not in the figure): a block that points at no task, dashed, such as a break or lunch; its menu has Edit Times…, Mark Done and Delete |
| TD7 | **Done block** (not in the figure): a completed task, or a ticked block of a task, greyed and struck through; click it for the task's card, drag it or use Edit Times… to change its times; its tick reopens the task or unticks the block, and a ticked block of an open multiple task, or of a standalone task with no open block, also has Add Another Block |
| TD8 | **Now line** (not in the figure): the red line, on today only |
| TD9 | **Side toggle**: Candidates / Waiting for, with a red count badge on Waiting for when anything is waiting |
| TD10 | **Candidate header**: the column header of the candidates, with the "Suggested" cell |
| TD11 | **Leftovers heading**: "Left over from earlier days" |
| TD12 | **Candidate row**: a task you can add to the plan (chevron on hover, double-click, or the menu) |
| TD13 | **Imported event**: an event of an imported calendar on the grid, indigo with a stripe down its left edge; it cannot be dragged, and tasks and blocks go round it; matched to a task, it shows a link and the task's name; its right-click menu has Match to Task…, Change Matched Task… and Unmatch (not in the figure) |
| TD14 | **All-day strip**: the imported events of whole days that cover the day, in indigo rows above the hour grid; a matched one shows a link icon and the task's name, and has the same right-click menu as TD13 (not in the figure) |
| TD15 | **Match to Task sheet**: opened from the menu of TD13 or TD14, a search field over the open tasks of the context; clicking a task matches the event to it (not in the figure) |
| TD16 | **Done section**: the heading "Done" at the end of the candidates, with a dimmed row, title struck through, for each task done on the day; the sliders panel of TD10 has the **Show done items** tick that hides it |

With the toggle on Review, the day column and the candidates column give way
to the day looked back on (see Review in the guide):

![Today in Review mode](images/ui/today-review.png)

| Label | Name |
|-------|------|
| TR1 | **Mode toggle**: Plan / Review, with Review picked |
| TR2 | **Day header**: ◀ ▶ arrows, the day reviewed and the Today button that comes back to today |
| TR3 | **Totals line**: minutes planned, logged and unplanned for the day |
| TR3a | **Ended blocks**: the blocks of tasks on the day that are over and not ticked, each with a tick box (on to begin with), the task and its step, the block's times and what ticking it does (Finished or Done for now); only shown while there are some, and not in the figure |
| TR4 | **Done heading**: the tasks planned for the day that were completed |
| TR5 | **List header**: the column header of the Done and Not done lists (Title and the time column) |
| TR6 | **Done row**: a completed task with its estimate ("~5m" where it is the default estimate) |
| TR7 | **Minutes field**: the minutes the task took that day, typed by hand; shows the estimate greyed while empty |
| TR8 | **Not done heading**: "Not done: decide", the tasks still planned for the day |
| TR9 | **Not done list**: each task gets a decision (defer, another day, remove from plan, wait for, someday, drop) |
| TR10 | **Unplanned time field**: minutes of the day spent on work that was not in the plan |
| TR11 | **One-line note**: a note kept with the day's review |
| TR12 | **Review Day button**: closes the review of the day and ticks the ended blocks left ticked in TR3a |
| TR13 | **Task card**: the card of the task picked in either list, the same as in Projects (here a multiple task, with its Entries) |

A time label that appears while you drag or hover a block is the **Block
tooltip**, for example "12:54 - 14:24 Review".

![The Edit Times dialog](images/ui/edit-times.png)

The **Edit Times dialog** (Edit Times… in a block's context menu, or a double
click on the block; on a block it changes only that block) has **Starts at** and **Ends at**, each with its **Now**
button (shown only when the calendar is on today) and, for a task or block already on the calendar, **Previous Task** and
**Next Task** buttons (off where nothing comes before or after), the **Keep
original duration** checkbox, the **Split into steps** checkbox and Cancel and OK.

![The Edit Times dialog with Split into steps ticked](images/ui/edit-times-split.png)

With Split into steps ticked it adds the **Defer** checkbox and **Second step from** and **Second step
to**, each with its **Now** button.

The **Import Calendar sheet** (File → Import Calendar…, or the button in Settings → Calendar, after picking an
`.ics` file) has two states. Choosing the days:

![The Import Calendar sheet](images/ui/import-calendar.png)

| Label | Name |
|-------|------|
| IC1 | **Source line**: the days the file holds and the furthest day that will be imported |
| IC2 | **First day** and **Last day** pickers, held to the file's days and the furthest day |
| IC3 | **Notes**: what the file holds that could not be imported properly (an unknown time zone, repeats Luthor does not read, events with no end) |
| IC4 | **Import button** (and Cancel) |

Then, once imported (not in the figure):

| Label | Name |
|-------|------|
| IC5 | **Result line**: how many events were added or updated |
| IC6 | **Missing list**: events the file no longer has in those days, each with a tick (ticked to begin with) |
| IC7 | **Remove and Keep All buttons**: Remove takes the ticked events off their days; Keep All leaves them |

### Calendar

![Calendar](images/ui/calendar.png)

| Label | Name |
|-------|------|
| CA1 | **Month heading**: "December 2026" |
| CA2 | **Day row**: one day in the **Day column**; Sundays are tinted, today is bold |
| CA3 | **Planned count**: the blue circle with the number of tasks planned that day |
| CA4 | **Due count**: the orange diamond with the number of tasks due that day |
| CA5 | **Today row**: the row of today, with its "Today" label |
| CA6 | **Day title**: the heading of the **Day tasks column** |
| CA7 | **Day task**: a task of the day, with its reason ("Planned" or "Due") |
| CA8 | **Add task button**: the plus at the end of the day's tasks, adds a task planned for the day (not in the figure) |

### Reviews

![Reviews](images/ui/reviews.png)

| Label | Name |
|-------|------|
| RV1 | **Review column**: the projects due, each with the day its review fell due |
| RV2 | **Review card**: the picked project's card, with the **Kind** buttons (Parallel / Sequential) |
| RV3 | **Mark Reviewed** button |
| RV4 | **Review interval** menu (Default, Daily, Weekly…) |
| RV5 | **Next review** field |
| RV6 | **Review task column**: every task of the project, sub-projects included, as one flat list |

### Tags

![Tags](images/ui/tags.png)

| Label | Name |
|-------|------|
| TG1 | **Tag column**: the context's tags |
| TG2 | **Tag row**: a tag with the count of open tasks that carry it, at the right |
| TG3 | **Tagged task column**: the tasks of the tag picked |
| TG4 | **Tag chip**: `@tag`, after a task's title |

### Settings

![Settings, Contexts](images/ui/settings-contexts.png)

| Label | Name |
|-------|------|
| ST1 | **Settings family column**: Global, Contexts, Tips, Calendar, This Mac |
| ST2 | **Settings list column**: the contexts, when Contexts is picked |
| ST3 | **Settings detail column**: the settings of the one picked |
| ST4 | **Accent toggle**: "Accent: Navy"; on gives this context its own accent |
| ST5 | **Accent swatches**: the eight colours |
| ST6 | **Add Context button**: the plus right under the last context; asks for a name |
| ST7 | **Delete Context button**: below the accent; asks first, disabled for the only context |
| ST8 | **Calendar settings column**: when Calendar is picked, the **Import Calendar… button** (as in the File menu) and the **Furthest calendar import stepper**, how many months ahead an import reaches |
| ST9 | **Subscribed calendars list** (Calendar column): a row for each calendar with its name, its context, a **Refresh button** (fetches and imports it; the Import Calendar sheet then shows the result) and a **Remove button** (minus). Under the name, a **Refresh automatically switch** with a **minutes stepper** beside it (greyed until the switch is on), and, after an automatic refresh found events the calendar no longer has, a line saying how many with a **Review… button** that opens the Import Calendar sheet (not in the figure) |
| ST10 | **Add a calendar form** (Calendar column): **Name**, **Secret address** (a hidden field) and **Context** picker, each with its label on a line above, and the **Add Calendar button** |
| ST11 | **Connected devices section** (This Mac column, with a shared folder): a row for each Mac with a log file there, with its event and file counts and when it last wrote; this Mac is marked, and every other row has a **Disconnect… button**. **Refresh Devices** looks again |
| ST12 | **Disconnected devices rows** (below the list): a device that was disconnected, by whom and when, with a **Forget button** |
| ST13 | **Disconnect sheet**: asks to disconnect a Mac; for one that wrote in the last 30 days it has a **Name field** that must hold the Mac's name before **Disconnect** is enabled |
| ST14 | **Disconnect Anyway button** (Connected devices section): shown after the Mac stayed connected; goes ahead without waiting for it |
| ST15 | **Disconnected Mac sheet**: shown on a Mac that was disconnected, with **Use Home Folder**, **Start Fresh** and **Rejoin** |
| ST16 | **Disconnect notice sheet**: shown on a Mac while another asks to disconnect it, with **Stay Connected** and **Let It Go Ahead** |

The figure has the accent toggle off, so ST5 is not shown, and it predates ST6. ST12 to ST16 have no figure yet.

The second figure shows ST1 with Calendar picked, and ST8, ST9 (with the Refresh automatically switch and minutes stepper, but no Review… line) and ST10.

![Settings, Calendar](images/ui/settings-calendar.png)

The third figure shows ST1 with This Mac picked, ST3, and ST11 with this Mac as the only device.

![Settings, This Mac](images/ui/settings-this-mac.png)

### Developer menu

A menu in the menu bar, after Plan. It has no figure.

| Label | Name |
|-------|------|
| DV1 | **Developer Mode item**: a tick while it is on; makes the diagnostics log verbose for 24 hours |
| DV2 | **Find Task by ID… item**: opens DV5; disabled while Developer Mode is off |
| DV3 | **Copy ID of Selected Item item**: copies the ID of the task selected, or of the project shown; disabled while Developer Mode is off or nothing is selected |
| DV4 | **Reveal Diagnostics Log item**: shows the file in the Finder |
| DV5 | **Find Task by ID sheet**: an **ID field** (the first eight characters as the log writes it, or a whole ID), a line that says when nothing or several items match, and **Cancel** and **Find** buttons |

## Where these names come from

The figures are screenshots of the Mac app with real text replaced by fake
text, numbered on top. The names follow the vocabulary of the
[user guide](user-guide.md) and the view files in `App/Luthor/`. When a name here
and a name in the guide differ, this page wins for talking about the UI and
the guide wins for what a feature does.
